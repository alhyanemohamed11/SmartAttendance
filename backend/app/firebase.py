"""Initialisation unique du Firebase Admin SDK.

Avec les émulateurs Firebase (`FIRESTORE_EMULATOR_HOST` /
`FIREBASE_AUTH_EMULATOR_HOST`, voir docs/SETUP_FIREBASE.md), aucun compte de
service n'est nécessaire.
"""

import os

import firebase_admin
from firebase_admin import credentials

from .config import Settings


def _exporter_emulateurs(settings: Settings) -> bool:
    """Le SDK lit les émulateurs dans l'environnement du processus : on y
    recopie les valeurs de `.env`. Renvoie vrai si un émulateur est utilisé."""
    for variable, valeur in (("FIRESTORE_EMULATOR_HOST", settings.firestore_emulator_host),
                             ("FIREBASE_AUTH_EMULATOR_HOST", settings.firebase_auth_emulator_host)):
        if valeur:
            os.environ.setdefault(variable, valeur)
    return bool(os.environ.get("FIRESTORE_EMULATOR_HOST") or os.environ.get("FIREBASE_AUTH_EMULATOR_HOST"))


class _IdentifiantsEmulateur(credentials.Base):
    """Identifiants anonymes : les émulateurs ne vérifient pas l'appelant."""

    def __init__(self, projet: str) -> None:
        self._projet = projet

    def get_credential(self):
        from google.auth.credentials import AnonymousCredentials

        return AnonymousCredentials()

    @property
    def project_id(self) -> str:
        return self._projet


class ConfigurationFirebaseError(RuntimeError):
    """Firebase est requis (AUTH_MODE=firebase ou DATA_BACKEND=firestore)
    mais le compte de service est introuvable ou invalide."""


def init_firebase(settings: Settings) -> firebase_admin.App:
    try:
        return firebase_admin.get_app()
    except ValueError:
        pass
    if _exporter_emulateurs(settings) and not settings.firebase_credentials:
        projet = settings.google_cloud_project
        return firebase_admin.initialize_app(_IdentifiantsEmulateur(projet), {"projectId": projet})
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
