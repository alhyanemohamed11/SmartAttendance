from datetime import datetime, timezone

import pytest
from fastapi.testclient import TestClient

from app.auth.tokens import DevTokenVerifier
from app.config import AuthMode, DataBackend, Settings
from app.main import create_app
from app.repositories.comptes import MemoireComptes
from app.repositories.depot import MemoireDepot
from app.repositories.profils import MemoireProfilRepository, donnees_demo
from app.services.metier import Contexte, services_metier

# Mercredi 9 décembre 2026, 11 h à Casablanca : horloge figée des tests.
MAINTENANT = datetime(2026, 12, 9, 10, 0, tzinfo=timezone.utc)


@pytest.fixture
def settings() -> Settings:
    return Settings(
        _env_file=None,
        auth_mode=AuthMode.dev,
        data_backend=DataBackend.memoire,
        cors_origins=["http://localhost:5000"],
    )


@pytest.fixture
def donnees():
    return donnees_demo(MAINTENANT)


@pytest.fixture
def contexte(settings, donnees) -> Contexte:
    return Contexte(depot=MemoireDepot(donnees), comptes=MemoireComptes(donnees),
                    fuseau=settings.app_timezone, parametres_defaut=settings.parametres_defaut,
                    horloge=lambda: MAINTENANT)


@pytest.fixture
def app(settings, donnees, contexte):
    """Application complète : profils et services métier sur les mêmes données."""
    return create_app(
        settings,
        token_verifier=DevTokenVerifier(),
        profils=MemoireProfilRepository(donnees),
        services=services_metier(contexte),
    )


@pytest.fixture
def client(app) -> TestClient:
    # raise_server_exceptions=False : on vérifie la réponse 500 renvoyée au
    # client au lieu de laisser l'exception remonter dans le test.
    return TestClient(app, raise_server_exceptions=False)


def bearer(uid: str) -> dict[str, str]:
    return {"Authorization": f"Bearer dev:{uid}"}
