"""Configuration lue depuis l'environnement (et le fichier `.env`)."""

from enum import Enum
from functools import lru_cache
from typing import Annotated

from pydantic import SecretStr, field_validator, model_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict


class AppEnv(str, Enum):
    development = "development"
    production = "production"


class AuthMode(str, Enum):
    firebase = "firebase"
    dev = "dev"


class DataBackend(str, Enum):
    firestore = "firestore"
    memoire = "memoire"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env", env_file_encoding="utf-8", extra="ignore"
    )

    app_env: AppEnv = AppEnv.development
    auth_mode: AuthMode = AuthMode.firebase
    data_backend: DataBackend = DataBackend.firestore
    firebase_credentials: str | None = None
    enable_docs: bool = True
    cors_origins: Annotated[list[str], NoDecode] = []
    app_timezone: str = "Africa/Casablanca"
    log_level: str = "INFO"

    # Émulateurs Firebase (développement) : ex. 127.0.0.1:8085 et 127.0.0.1:9099.
    firestore_emulator_host: str | None = None
    firebase_auth_emulator_host: str | None = None
    google_cloud_project: str = "demo-smartattendance"

    # IA désactivée volontairement (CONTRAT_IA.md §10) : les routes IA
    # répondent 503 et le mobile bascule sur l'appel manuel.
    ia_force_unavailable: bool = False

    # Emails aux étudiants (absence, seuil atteint) via le SMTP de Gmail.
    # SMTP_PASSWORD est un « mot de passe d'application » Google (16 lettres),
    # jamais le mot de passe du compte, et uniquement dans `.env`.
    email_enabled: bool = False
    smtp_host: str = "smtp.gmail.com"
    smtp_port: int = 587
    smtp_user: str | None = None
    smtp_password: SecretStr | None = None
    email_from_name: str = "SmartAttendance"

    # Paramètres par défaut, utilisés tant que `parametres/application`
    # n'existe pas en base (CONTRAT_FIRESTORE.md §2.14).
    seuil_bas: float = 0.90
    seuil_haut: float = 1.10
    voix_seuil_present: float = 0.75
    voix_seuil_verifier: float = 0.55
    poids_visage: float = 0.6
    poids_voix: float = 0.4
    seuil_absences: int = 4

    @field_validator("cors_origins", mode="before")
    @classmethod
    def _split_origins(cls, v: object) -> object:
        if isinstance(v, str):
            return [o.strip() for o in v.split(",") if o.strip()]
        return v

    @field_validator("firebase_credentials", "firestore_emulator_host", "firebase_auth_emulator_host",
                     "smtp_user", "smtp_password", mode="before")
    @classmethod
    def _vide_vers_none(cls, v: object) -> object:
        return v or None

    @model_validator(mode="after")
    def _emails_complets(self) -> "Settings":
        if self.email_enabled and not (self.smtp_user and self.smtp_password):
            raise ValueError("EMAIL_ENABLED=true exige SMTP_USER et SMTP_PASSWORD.")
        return self

    @model_validator(mode="after")
    def _securite_production(self) -> "Settings":
        if self.app_env is AppEnv.production:
            if self.auth_mode is AuthMode.dev:
                raise ValueError("AUTH_MODE=dev est interdit en production.")
            if self.data_backend is DataBackend.memoire:
                raise ValueError("DATA_BACKEND=memoire est interdit en production.")
            if self.utilise_emulateurs:
                raise ValueError("Les émulateurs Firebase sont interdits en production.")
        return self

    @property
    def utilise_emulateurs(self) -> bool:
        return bool(self.firestore_emulator_host or self.firebase_auth_emulator_host)

    @property
    def parametres_defaut(self) -> dict[str, float | int]:
        return {k: getattr(self, k) for k in (
            "seuil_bas", "seuil_haut", "voix_seuil_present", "voix_seuil_verifier",
            "poids_visage", "poids_voix", "seuil_absences")}

    @property
    def utilise_firebase(self) -> bool:
        return (
            self.auth_mode is AuthMode.firebase
            or self.data_backend is DataBackend.firestore
        )


@lru_cache
def get_settings() -> Settings:
    return Settings()
