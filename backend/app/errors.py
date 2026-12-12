"""Format d'erreur uniforme `{code, message}` (CONTRAT_API.md §1.1).

Toute réponse d'erreur — erreur métier, validation Pydantic, 404 de route,
exception imprévue — contient exactement les deux clés `code` et `message`.
"""

import logging

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

logger = logging.getLogger("smartattendance.errors")


class ApiError(Exception):
    """Erreur métier renvoyée telle quelle au client."""

    def __init__(self, status_code: int, code: str, message: str) -> None:
        super().__init__(message)
        self.status_code = status_code
        self.code = code
        self.message = message


# Erreurs courantes du contrat ------------------------------------------------

def non_authentifie() -> ApiError:
    return ApiError(401, "non_authentifie", "Authentification requise.")


def token_invalide() -> ApiError:
    return ApiError(401, "token_invalide", "Jeton d'authentification invalide.")


def token_expire() -> ApiError:
    return ApiError(401, "token_expire", "Session expirée. Reconnectez-vous.")


def compte_desactive() -> ApiError:
    return ApiError(
        403, "compte_desactive", "Ce compte est désactivé. Contactez l'administration."
    )


def profil_introuvable() -> ApiError:
    return ApiError(
        403,
        "profil_introuvable",
        "Aucun profil n'est associé à ce compte. Contactez l'administration.",
    )


def acces_refuse() -> ApiError:
    return ApiError(403, "acces_refuse", "Accès refusé.")


def introuvable(message: str = "Ressource introuvable.") -> ApiError:
    return ApiError(404, "introuvable", message)


# Gestionnaires -------------------------------------------------------------------

def _reponse(status_code: int, code: str, message: str, headers=None) -> JSONResponse:
    return JSONResponse(
        status_code=status_code,
        content={"code": code, "message": message},
        headers=headers,
    )


_MESSAGES_HTTP = {
    400: ("requete_invalide", "Requête invalide."),
    401: ("non_authentifie", "Authentification requise."),
    403: ("acces_refuse", "Accès refusé."),
    404: ("introuvable", "Ressource introuvable."),
    405: ("methode_non_autorisee", "Méthode non autorisée pour cette route."),
}


def _champ(loc: tuple) -> str:
    # ("body", "groupe_id") -> "groupe_id" ; ("query", "limit") -> "limit"
    parties = [str(p) for p in loc if p not in ("body", "query", "path", "header")]
    return ".".join(parties) or "requête"


def install_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(ApiError)
    async def _api_error(_: Request, exc: ApiError) -> JSONResponse:
        return _reponse(exc.status_code, exc.code, exc.message)

    @app.exception_handler(RequestValidationError)
    async def _validation(_: Request, exc: RequestValidationError) -> JSONResponse:
        erreurs = exc.errors()
        if any(e.get("type") == "json_invalid" for e in erreurs):
            return _reponse(400, "requete_invalide", "Corps de requête illisible (JSON invalide).")
        premiere = erreurs[0] if erreurs else {}
        champ = _champ(tuple(premiere.get("loc", ())))
        detail = premiere.get("msg", "valeur invalide")
        return _reponse(422, "validation_echouee", f"Champ « {champ} » invalide : {detail}.")

    @app.exception_handler(StarletteHTTPException)
    async def _http(_: Request, exc: StarletteHTTPException) -> JSONResponse:
        code, message = _MESSAGES_HTTP.get(
            exc.status_code, ("erreur_http", "Une erreur est survenue.")
        )
        return _reponse(exc.status_code, code, message, getattr(exc, "headers", None))

    @app.exception_handler(Exception)
    async def _interne(request: Request, exc: Exception) -> JSONResponse:
        # Le détail reste dans les logs, jamais dans la réponse.
        logger.exception("Erreur interne sur %s %s", request.method, request.url.path)
        return _reponse(500, "erreur_interne", "Erreur interne du serveur. Réessayez plus tard.")
