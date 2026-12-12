"""Vérification du jeton `Authorization: Bearer <ID token Firebase>`."""

import logging
from typing import Protocol

from ..errors import token_expire, token_invalide

logger = logging.getLogger("smartattendance.auth")


class TokenVerifier(Protocol):
    def uid(self, token: str) -> str:
        """Renvoie l'UID du jeton, ou lève `ApiError` (401)."""
        ...


class FirebaseTokenVerifier:
    """Mode réel : le Firebase Admin SDK vérifie signature et expiration."""

    def __init__(self, app=None) -> None:
        self._app = app

    def uid(self, token: str) -> str:
        from firebase_admin import auth

        try:
            decoded = auth.verify_id_token(token, app=self._app)
        except auth.ExpiredIdTokenError as e:
            raise token_expire() from e
        except (auth.InvalidIdTokenError, auth.RevokedIdTokenError, ValueError) as e:
            raise token_invalide() from e
        except auth.CertificateFetchError:
            # Panne réseau vers Google : erreur serveur, pas une faute du client.
            logger.exception("Impossible de récupérer les certificats Firebase")
            raise
        return decoded["uid"]


class DevTokenVerifier:
    """Mode `AUTH_MODE=dev` : accepte `dev:<uid>`. Interdit en production
    (refusé au démarrage par la configuration)."""

    PREFIXE = "dev:"

    def uid(self, token: str) -> str:
        if not token.startswith(self.PREFIXE) or len(token) == len(self.PREFIXE):
            raise token_invalide()
        return token[len(self.PREFIXE):]
