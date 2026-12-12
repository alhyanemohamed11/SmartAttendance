"""Socle : santé, format d'erreur uniforme, CORS, configuration."""

import pytest
from fastapi import APIRouter, Depends
from pydantic import BaseModel, ValidationError

from app.config import AppEnv, AuthMode, DataBackend, Settings
from app.deps import exiger_roles
from app.schemas.communs import Role

from .conftest import bearer


def _erreur(r, status: int, code: str) -> None:
    assert r.status_code == status, r.text
    corps = r.json()
    assert set(corps) == {"code", "message"}, corps
    assert corps["code"] == code
    assert corps["message"]


def test_health_est_public(client):
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json() == {"status": "ok"}
    assert r.headers["X-Request-ID"]


def test_route_inconnue_404_introuvable(client):
    _erreur(client.get("/api/nexiste-pas"), 404, "introuvable")


def test_methode_non_autorisee(client):
    _erreur(client.delete("/health"), 405, "methode_non_autorisee")


class _Corps(BaseModel):
    nom: str
    heures: int


@pytest.fixture
def client_test(app, client):
    """Ajoute des routes de test pour la validation, les rôles et les 500."""
    r = APIRouter()

    @r.post("/test/corps")
    def corps(c: _Corps):
        return c

    @r.get("/test/admin", dependencies=[Depends(exiger_roles(Role.admin))])
    def admin_seulement():
        return {"ok": True}

    @r.get("/test/panne")
    def panne():
        raise RuntimeError("secret interne")

    app.include_router(r)
    return client


def test_validation_pydantic_422(client_test):
    r = client_test.post("/test/corps", json={"nom": "Crypto", "heures": "beaucoup"})
    _erreur(r, 422, "validation_echouee")
    assert "heures" in r.json()["message"]


def test_json_illisible_400(client_test):
    r = client_test.post(
        "/test/corps", content=b"{pas du json", headers={"Content-Type": "application/json"}
    )
    _erreur(r, 400, "requete_invalide")


def test_erreur_interne_500_sans_detail(client_test):
    r = client_test.get("/test/panne")
    _erreur(r, 500, "erreur_interne")
    assert "secret" not in r.text


def test_roles_admin_accepte(client_test):
    assert client_test.get("/test/admin", headers=bearer("a1")).status_code == 200


@pytest.mark.parametrize("uid", ["p1", "e1"])
def test_roles_autres_refuses(client_test, uid):
    _erreur(client_test.get("/test/admin", headers=bearer(uid)), 403, "acces_refuse")


def test_cors_origine_autorisee(client):
    r = client.options(
        "/api/me",
        headers={
            "Origin": "http://localhost:5000",
            "Access-Control-Request-Method": "GET",
            "Access-Control-Request-Headers": "Authorization",
        },
    )
    assert r.status_code == 200
    assert r.headers["access-control-allow-origin"] == "http://localhost:5000"


def test_docs_desactivables(settings):
    from app.auth.tokens import DevTokenVerifier
    from app.main import create_app
    from app.repositories.profils import MemoireProfilRepository
    from fastapi.testclient import TestClient

    settings.enable_docs = False
    app = create_app(settings, token_verifier=DevTokenVerifier(), profils=MemoireProfilRepository())
    c = TestClient(app)
    assert c.get("/docs").status_code == 404
    assert c.get("/openapi.json").status_code == 404


def test_cors_origins_depuis_texte():
    s = Settings(_env_file=None, cors_origins="http://a.ma, http://b.ma ,")
    assert s.cors_origins == ["http://a.ma", "http://b.ma"]


@pytest.mark.parametrize(
    "options",
    [
        {"auth_mode": AuthMode.dev, "data_backend": DataBackend.firestore},
        {"auth_mode": AuthMode.firebase, "data_backend": DataBackend.memoire},
    ],
)
def test_modes_de_dev_interdits_en_production(options):
    with pytest.raises(ValidationError):
        Settings(_env_file=None, app_env=AppEnv.production, **options)
