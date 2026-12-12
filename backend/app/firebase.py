"""Initialisation unique du Firebase Admin SDK."""

import firebase_admin
from firebase_admin import credentials

from .config import Settings


class ConfigurationFirebaseError(RuntimeError):
    """Firebase est requis (AUTH_MODE=firebase ou DATA_BACKEND=firestore)
    mais le compte de service est introuvable ou invalide."""


def init_firebase(settings: Settings) -> firebase_admin.App:
    try:
        return firebase_admin.get_app()
    except ValueError:
        pass
    try:
        cred = (
            credentials.Certificate(settings.firebase_credentials)
            if settings.firebase_credentials
            else credentials.ApplicationDefault()
        )
        app = firebase_admin.initialize_app(cred)
        # Force la lecture des identifiants maintenant plutôt qu'à la 1re requête.
        cred.get_credential()
        return app
    except Exception as e:  # noqa: BLE001 - message d'aide unique au démarrage
        raise ConfigurationFirebaseError(
            "Firebase n'est pas configuré. Renseignez FIREBASE_CREDENTIALS (chemin "
            "du JSON du compte de service) dans backend/.env, ou démarrez en mode "
            "local avec AUTH_MODE=dev et DATA_BACKEND=memoire. "
            f"Détail : {e}"
        ) from e
