"""Tests sur les émulateurs Firebase (Auth + Firestore), ignorés sans eux.

Lancer les émulateurs depuis la racine du dépôt, puis les tests :

    firebase emulators:start --only firestore,auth --project demo-smartattendance
    FIRESTORE_EMULATOR_HOST=127.0.0.1:8085 FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 \\
        pytest tests/test_emulateurs.py
"""

import json
import os
import urllib.error
import urllib.request

import pytest

pytestmark = pytest.mark.skipif(
    not (os.environ.get("FIRESTORE_EMULATOR_HOST") and os.environ.get("FIREBASE_AUTH_EMULATOR_HOST")),
    reason="émulateurs Firebase non lancés",
)

PROJET = os.environ.get("GOOGLE_CLOUD_PROJECT", "demo-smartattendance")
MDP = "DemoSmart2026"


def _post(url, corps, entetes=None):
    r = urllib.request.Request(url, data=json.dumps(corps).encode(), method="POST",
                               headers={"Content-Type": "application/json", **(entetes or {})})
    with urllib.request.urlopen(r) as rep:
        return json.load(rep)


def connexion(email, mdp=MDP) -> str:
    """Connexion comme le ferait le mobile (Firebase Auth) → ID token."""
    hote = os.environ["FIREBASE_AUTH_EMULATOR_HOST"]
    return _post(f"http://{hote}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo",
                 {"email": email, "password": mdp, "returnSecureToken": True})["idToken"]


def acces_client(methode, chemin, jeton=None, corps=None) -> int:
    """Requête REST Firestore telle qu'un téléphone pourrait la faire."""
    hote = os.environ["FIRESTORE_EMULATOR_HOST"]
    url = f"http://{hote}/v1/projects/{PROJET}/databases/(default)/documents/{chemin}"
    entetes = {"Content-Type": "application/json"}
    if jeton:
        entetes["Authorization"] = f"Bearer {jeton}"
    r = urllib.request.Request(url, method=methode, headers=entetes,
                               data=json.dumps(corps).encode() if corps is not None else None)
    try:
        with urllib.request.urlopen(r) as rep:
            return rep.status
    except urllib.error.HTTPError as e:
        return e.code


@pytest.fixture(scope="module")
def firebase():
    from firebase_admin import auth, firestore

    from app.config import AuthMode, DataBackend, Settings
    from app.firebase import init_firebase
    from scripts.seed import semer

    settings = Settings(_env_file=None, auth_mode=AuthMode.firebase, data_backend=DataBackend.firestore)
    app = init_firebase(settings)
    semer(firestore.client(app), auth, app, mot_de_passe=MDP, reinitialiser=True)
    return app


def test_seed_cree_comptes_et_claims(firebase):
    from firebase_admin import auth

    jeton = auth.verify_id_token(connexion("k.benjelloun@fstg.ac.ma"), app=firebase)
    assert jeton["uid"] == "p1" and jeton["role"] == "professeur"
    assert auth.get_user("x1", app=firebase).disabled is True


@pytest.mark.parametrize("chemin", ["utilisateurs/e1", "etudiants/e1", "absences", "parametres/application"])
def test_regles_refusent_toute_lecture_client(firebase, chemin):
    jeton = connexion("y.elidrissi@fstg.ac.ma")
    assert acces_client("GET", chemin) == 403
    assert acces_client("GET", chemin, jeton) == 403


def test_regles_refusent_toute_ecriture_client(firebase):
    jeton = connexion("scolarite@fstg.ac.ma")  # même un admin
    corps = {"fields": {"role": {"stringValue": "admin"}}}
    assert acces_client("PATCH", "utilisateurs/e1", jeton, corps) == 403
    assert acces_client("DELETE", "seances/x", jeton) == 403


def test_api_en_mode_firebase(firebase):
    from fastapi.testclient import TestClient

    from app.config import AuthMode, DataBackend, Settings
    from app.main import create_app

    client = TestClient(create_app(Settings(_env_file=None, auth_mode=AuthMode.firebase,
                                            data_backend=DataBackend.firestore)))
    h = {"Authorization": f"Bearer {connexion('y.elidrissi@fstg.ac.ma')}"}
    assert client.post("/api/session", headers=h).json()["detail"] == "SIT2 – G1 · SIT24-001"
    assert client.get("/api/me/accueil", headers=h).status_code == 200
    assert client.get("/api/admin/dashboard", headers=h).json()["code"] == "acces_refuse"
