"""Configuration lue depuis l'environnement (et le fichier `.env`)."""

from enum import Enum
from functools import lru_cache
from typing import Annotated

from pydantic import field_validator, model_validator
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

    @field_validator("cors_origins", mode="before")
    @classmethod
    def _split_origins(cls, v: object) -> object:
        if isinstance(v, str):
            return [o.strip() for o in v.split(",") if o.strip()]
        return v

    @field_validator("firebase_credentials", mode="before")
    @classmethod
    def _vide_vers_none(cls, v: object) -> object:
        return v or None

    @model_validator(mode="after")
    def _securite_production(self) -> "Settings":
        if self.app_env is AppEnv.production:
            if self.auth_mode is AuthMode.dev:
                raise ValueError("AUTH_MODE=dev est interdit en production.")
            if self.data_backend is DataBackend.memoire:
                raise ValueError("DATA_BACKEND=memoire est interdit en production.")
        return self

    @property
    def utilise_firebase(self) -> bool:
        return (
            self.auth_mode is AuthMode.firebase
            or self.data_backend is DataBackend.firestore
        )


@lru_cache
def get_settings() -> Settings:
    return Settings()
