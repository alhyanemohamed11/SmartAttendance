"""Point d'entrée (depuis `backend/`) :

    uvicorn app.main:create_app --factory --reload

L'application est construite à la demande (`--factory`) : importer ce module
ne lit pas la configuration et n'initialise pas Firebase.
"""

import logging
import time
import uuid

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware

from .auth.tokens import DevTokenVerifier, FirebaseTokenVerifier, TokenVerifier
from .config import AuthMode, DataBackend, Settings, get_settings
from .errors import install_error_handlers
from .repositories.comptes import FirebaseComptes, MemoireComptes
from .repositories.demo import donnees_demo
from .repositories.depot import FirestoreDepot, MemoireDepot
from .repositories.profils import (
    FirestoreProfilRepository,
    MemoireProfilRepository,
    ProfilRepository,
)
from .routers import absences, divers, health, ia, reclamations, referentiel, seances, session, utilisateurs
from .services import Services
from .services.metier import Contexte, services_metier

logger = logging.getLogger("smartattendance.http")


def construire_emails(settings: Settings):
    """Service d'envoi d'emails : désactivé sauf `EMAIL_ENABLED=true`."""
    from .services.emails import ClientSmtp, EmailArrierePlan, EmailDesactive

    if not settings.email_enabled:
        return EmailDesactive()
    client = ClientSmtp(
        hote=settings.smtp_host, port=settings.smtp_port, utilisateur=settings.smtp_user,
        mot_de_passe=settings.smtp_password.get_secret_value(), nom_expediteur=settings.email_from_name,
    )
    logger.info("Emails activés : expéditeur %s via %s:%d", settings.smtp_user,
                settings.smtp_host, settings.smtp_port)
    return EmailArrierePlan(client)


def create_app(
    settings: Settings | None = None,
    *,
    token_verifier: TokenVerifier | None = None,
    profils: ProfilRepository | None = None,
    services: Services | None = None,
) -> FastAPI:
    """Construit l'application. Les tests injectent `token_verifier`,
    `profils` et `services` pour fonctionner sans Firebase.

    Sans `services`, les services métier sont branchés sur les mêmes données
    que les profils : Firestore, ou la démonstration en mémoire."""
    settings = settings or get_settings()
    logging.basicConfig(
        level=settings.log_level.upper(),
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )

    app = FastAPI(
        title="SmartAttendance API",
        version="0.1.0",
        docs_url="/docs" if settings.enable_docs else None,
        redoc_url=None,
        openapi_url="/openapi.json" if settings.enable_docs else None,
    )
    app.state.settings = settings

    firebase_app = None
    besoin_firebase = (token_verifier is None and settings.auth_mode is AuthMode.firebase) or (
        (profils is None or services is None) and settings.data_backend is DataBackend.firestore
    )
    if besoin_firebase:
        from .firebase import init_firebase

        firebase_app = init_firebase(settings)

    if token_verifier is None:
        token_verifier = (
            DevTokenVerifier()
            if settings.auth_mode is AuthMode.dev
            else FirebaseTokenVerifier(firebase_app)
        )
    if settings.data_backend is DataBackend.memoire:
        donnees = donnees_demo(fuseau=settings.app_timezone)
        depot, comptes = MemoireDepot(donnees), MemoireComptes(donnees)
        if profils is None:
            profils = MemoireProfilRepository(donnees)
    else:
        from firebase_admin import firestore

        client = firestore.client(firebase_app)
        depot, comptes = FirestoreDepot(client), FirebaseComptes(firebase_app)
        if profils is None:
            profils = FirestoreProfilRepository(client)

    app.state.token_verifier = token_verifier
    app.state.profils = profils
    if services is None:
        contexte = Contexte(
            depot=depot, comptes=comptes, fuseau=settings.app_timezone,
            parametres_defaut=settings.parametres_defaut, emails=construire_emails(settings),
        )
        services = services_metier(contexte)
        if not settings.ia_force_unavailable:
            # Facial branché ; le vocal et le combiné restent 503 tant
            # qu'ils ne sont pas implémentés (CONTRAT_IA.md §10 et §22).
            from .ai.service import ServiceIA
            from .ai.service_visage import ServiceVisage
            from .ai.service_voix import ServiceVoix

            services.ia = ServiceIA(ServiceVisage(contexte),
                                    service_voix=ServiceVoix(contexte))
    app.state.services = services

    if settings.cors_origins:
        app.add_middleware(
            CORSMiddleware,
            allow_origins=settings.cors_origins,
            allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE"],
            allow_headers=["Authorization", "Content-Type"],
        )

    @app.middleware("http")
    async def journaliser(request: Request, call_next):
        # Méthode, chemin, statut, durée. Jamais d'en-têtes ni de corps : le
        # jeton et les données personnelles restent hors des logs.
        request_id = request.headers.get("X-Request-ID") or uuid.uuid4().hex[:12]
        debut = time.perf_counter()
        response = await call_next(request)
        duree = (time.perf_counter() - debut) * 1000
        logger.info(
            "%s %s %s %.0fms id=%s uid=%s",
            request.method,
            request.url.path,
            response.status_code,
            duree,
            request_id,
            getattr(request.state, "uid", "-"),
        )
        response.headers["X-Request-ID"] = request_id
        return response

    install_error_handlers(app)
    app.include_router(health.router)
    for module in (session, utilisateurs, referentiel, seances, absences, reclamations, divers, ia):
        app.include_router(module.router)
    return app
