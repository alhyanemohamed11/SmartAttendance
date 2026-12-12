import pytest
from fastapi.testclient import TestClient

from app.auth.tokens import DevTokenVerifier
from app.config import AuthMode, DataBackend, Settings
from app.main import create_app
from app.repositories.profils import MemoireProfilRepository, donnees_demo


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
    return donnees_demo()


@pytest.fixture
def app(settings, donnees):
    return create_app(
        settings,
        token_verifier=DevTokenVerifier(),
        profils=MemoireProfilRepository(donnees),
    )


@pytest.fixture
def client(app) -> TestClient:
    # raise_server_exceptions=False : on vérifie la réponse 500 renvoyée au
    # client au lieu de laisser l'exception remonter dans le test.
    return TestClient(app, raise_server_exceptions=False)


def bearer(uid: str) -> dict[str, str]:
    return {"Authorization": f"Bearer dev:{uid}"}
