"""Session et authentification (CONTRAT_API.md §3.1, §1.1)."""

import pytest
from firebase_admin import auth as fb_auth

from app.auth.tokens import FirebaseTokenVerifier
from app.errors import ApiError

from .conftest import bearer


def _erreur(r, status: int, code: str) -> None:
    assert r.status_code == status, r.text
    assert set(r.json()) == {"code", "message"}
    assert r.json()["code"] == code


@pytest.mark.parametrize("methode,route", [("post", "/api/session"), ("get", "/api/me")])
def test_profil_etudiant(client, methode, route):
    r = getattr(client, methode)(route, headers=bearer("e1"))
    assert r.status_code == 200, r.text
    assert r.json() == {
        "id": "e1",
        "email": "y.elidrissi@fstg.ac.ma",
        "prenom": "Yasmine",
        "nom": "El Idrissi",
        "role": "etudiant",
        "actif": True,
        "detail": "SIT2 – G1 · SIT24-001",
        "departement": None,
        "avatar_index": 0,
        "groupe_id": "sit2-g1",
        "matricule": "SIT24-001",
        "enrole_visage": True,
        "enrole_voix": False,
    }


def test_embedding_jamais_renvoye(client):
    r = client.get("/api/me", headers=bearer("e1"))
    assert "embedding" not in r.text


def test_profil_professeur_sans_champs_etudiant(client):
    r = client.post("/api/session", headers=bearer("p1"))
    assert r.status_code == 200
    corps = r.json()
    assert corps["role"] == "professeur"
    assert corps["detail"] == "Département Informatique"
    for champ in ("groupe_id", "matricule", "enrole_visage", "enrole_voix"):
        assert corps[champ] is None


def test_enrole_voix_si_empreinte(donnees, app, client):
    donnees["empreintes_voix"]["e1"] = {"etudiant_id": "e1"}
    assert client.get("/api/me", headers=bearer("e1")).json()["enrole_voix"] is True


def test_sans_entete_401(client):
    _erreur(client.get("/api/me"), 401, "non_authentifie")


@pytest.mark.parametrize("entete", ["dev:e1", "Basic abc", "Bearer ", "Bearer"])
def test_entete_mal_forme_401(client, entete):
    _erreur(client.get("/api/me", headers={"Authorization": entete}), 401, "non_authentifie")


def test_jeton_invalide_401(client):
    r = client.get("/api/me", headers={"Authorization": "Bearer nimporte-quoi"})
    _erreur(r, 401, "token_invalide")


def test_profil_introuvable_403(client):
    _erreur(client.get("/api/me", headers=bearer("inconnu")), 403, "profil_introuvable")


def test_role_inconnu_403(donnees, client):
    donnees["utilisateurs"]["p1"]["role"] = "superadmin"
    _erreur(client.get("/api/me", headers=bearer("p1")), 403, "profil_introuvable")


def test_compte_desactive_403(client):
    _erreur(client.post("/api/session", headers=bearer("x1")), 403, "compte_desactive")


# --- Vérificateur Firebase : correspondance des erreurs du SDK ---------------


def _verificateur_qui_leve(monkeypatch, exc):
    def faux_verify(token, app=None):
        raise exc

    monkeypatch.setattr(fb_auth, "verify_id_token", faux_verify)
    return FirebaseTokenVerifier()


def test_firebase_jeton_expire(monkeypatch):
    v = _verificateur_qui_leve(monkeypatch, fb_auth.ExpiredIdTokenError("expiré", None))
    with pytest.raises(ApiError) as e:
        v.uid("x")
    assert (e.value.status_code, e.value.code) == (401, "token_expire")


def test_firebase_jeton_invalide(monkeypatch):
    v = _verificateur_qui_leve(monkeypatch, fb_auth.InvalidIdTokenError("invalide"))
    with pytest.raises(ApiError) as e:
        v.uid("x")
    assert (e.value.status_code, e.value.code) == (401, "token_invalide")


def test_firebase_jeton_valide(monkeypatch):
    monkeypatch.setattr(fb_auth, "verify_id_token", lambda token, app=None: {"uid": "p1"})
    assert FirebaseTokenVerifier().uid("x") == "p1"
