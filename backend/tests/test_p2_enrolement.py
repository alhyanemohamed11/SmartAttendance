"""Personne 2 — préparation de la référence et enrôlement persistant.

Détection et FaceNet sont simulés : on teste la logique de la personne 2
(nombre de photos, cohérence, consentement, écriture atomique, ré-enrôlement,
révocation). Les données sont celles de démonstration :
e22 actif non enrôlé, e23 désactivé, e1 déjà enrôlé, p1 professeur.
"""

import os
from dataclasses import replace

import numpy as np
import pytest

from app.ai import enrolement
from app.ai.enrolement import EnrolementVisage, preparer_reference
from app.ai.types import Observation, Visage
from app.errors import ApiError
from app.repositories.profils import Profil
from app.schemas.communs import Role
from app.services.interfaces import Fichier

from .conftest import MAINTENANT, bearer

A = bearer("a1")
ADMIN = Profil("a1", "scolarite@fstg.ac.ma", "Nadia", "Berrada", Role.admin, True)
PROF = Profil("p1", "k.benjelloun@fstg.ac.ma", "Karim", "Benjelloun", Role.professeur, True)


def photo(i=0):
    return Fichier(nom=f"p{i}.jpg", type_mime="image/jpeg", contenu=f"photo-{i}".encode())


def unitaire(*indices):
    v = np.zeros(512, dtype=np.float64)
    for i in indices:
        v[i] = 1
    return (v / np.linalg.norm(v)).astype(np.float32)


# ------------------------------------------------------------ preparer_reference

@pytest.fixture
def pipeline(monkeypatch):
    """Détection : 1 visage par photo ; FaceNet : vecteur choisi par photo."""
    etat = {"vecteurs": {}, "detections": {}}

    def detecter(contenu, index):
        n = etat["detections"].get(index, 1)
        if n == 0:
            raise ApiError(422, "aucun_visage", "La photo doit contenir exactement un visage.")
        if n > 1:
            raise ApiError(422, "plusieurs_visages", "La photo doit contenir exactement un visage.")
        return [Visage(index, 0, (0, 0, 60, 60), 0.99, None)]

    def extraire(visages):
        return [Observation(v.photo_index, v.visage_index,
                            etat["vecteurs"].get(v.photo_index, unitaire(0)))
                for v in visages]

    monkeypatch.setattr(enrolement.detection, "detecter", detecter)
    monkeypatch.setattr(enrolement.embeddings, "extraire", extraire)
    return etat


def test_reference_une_photo(pipeline):
    ref = preparer_reference([photo()])
    assert ref.shape == (512,) and ref.dtype == np.float32
    assert abs(np.linalg.norm(ref) - 1) < 1e-4


def test_reference_agrege_les_photos(pipeline):
    pipeline["vecteurs"] = {0: unitaire(0), 1: unitaire(0, 1), 2: unitaire(0, 2)}
    ref = preparer_reference([photo(0), photo(1), photo(2)])
    moyenne = (unitaire(0) + unitaire(0, 1) + unitaire(0, 2)) / 3
    assert np.allclose(ref, moyenne / np.linalg.norm(moyenne), atol=1e-6)


@pytest.mark.parametrize("n", [0, 6])
def test_nombre_de_photos(pipeline, n):
    with pytest.raises(ApiError) as exc:
        preparer_reference([photo(i) for i in range(n)])
    assert (exc.value.status_code, exc.value.code) == (422, "validation_echouee")


@pytest.mark.parametrize("nb,code", [(0, "aucun_visage"), (2, "plusieurs_visages")])
def test_un_seul_visage_par_photo(pipeline, nb, code):
    pipeline["detections"] = {1: nb}
    with pytest.raises(ApiError) as exc:
        preparer_reference([photo(0), photo(1)])
    assert (exc.value.status_code, exc.value.code) == (422, code)


def test_photos_de_personnes_differentes(pipeline):
    pipeline["vecteurs"] = {0: unitaire(0), 1: unitaire(1)}  # distance √2 ≈ 1,41
    with pytest.raises(ApiError) as exc:
        preparer_reference([photo(0), photo(1)])
    assert exc.value.code == "validation_echouee"


# ------------------------------------------------------------ enrôlement persistant

class Preparation:
    """`preparer_reference` simulé, qui compte ses appels."""

    def __init__(self, resultat=None, erreur=None, effet=None):
        self.resultat = unitaire(3) if resultat is None else resultat
        self.erreur, self.effet, self.appels = erreur, effet, 0

    def __call__(self, photos):
        self.appels += 1
        if self.effet:
            self.effet()
        if self.erreur:
            raise self.erreur
        return self.resultat


def etudiant(donnees, uid):
    return donnees["etudiants"][uid]


def journaux(donnees):
    return [j for j in donnees["journaux"].values() if j["type"] == "enrolement"]


def test_enrolement_reussi(contexte, donnees):
    e = etudiant(donnees, "e22")
    assert e["enrole_visage"] is False and e["consentement_biometrique"] is False

    out = EnrolementVisage(contexte, Preparation()).enroler(ADMIN, "e22", [photo(0), photo(1), photo(2)])

    assert out.model_dump() == {"etudiant_id": "e22", "modalite": "visage", "enrole": True,
                                "nb_echantillons": 3, "qualite": None}
    e = etudiant(donnees, "e22")
    assert e["embedding_visage"] == unitaire(3).astype(float).tolist()
    assert len(e["embedding_visage"]) == 512 and all(type(x) is float for x in e["embedding_visage"])
    assert e["enrole_visage"] is True and e["enrole_visage_le"] == MAINTENANT
    assert e["consentement_biometrique"] is True and e["consentement_le"] == MAINTENANT
    (j,) = journaux(donnees)
    assert j["action"] == "enrolement.visage" and j["acteur_id"] == "a1"
    assert j["details"] == {"etudiant_id": "e22", "nb_photos": 3}
    assert "embedding" not in repr(j)


def test_reenrolement_remplace_et_garde_le_consentement(contexte, donnees):
    avant = etudiant(donnees, "e1")["consentement_le"]
    EnrolementVisage(contexte, Preparation(unitaire(9))).enroler(ADMIN, "e1", [photo()])
    e = etudiant(donnees, "e1")
    assert e["embedding_visage"][9] == 1.0 and e["consentement_le"] == avant
    assert journaux(donnees)[0]["action"] == "enrolement.visage.renouvele"


@pytest.mark.parametrize("erreur", [
    ApiError(422, "aucun_visage", "x"),
    ApiError(422, "plusieurs_visages", "x"),
    ApiError(422, "validation_echouee", "x"),
])
def test_echec_sans_ecriture_partielle(contexte, donnees, erreur):
    avant = dict(etudiant(donnees, "e1"))
    nb_journaux = len(donnees["journaux"])
    with pytest.raises(ApiError) as exc:
        EnrolementVisage(contexte, Preparation(erreur=erreur)).enroler(ADMIN, "e1", [photo()])
    assert exc.value.code == erreur.code
    assert etudiant(donnees, "e1") == avant  # l'ancienne référence valide reste
    assert len(donnees["journaux"]) == nb_journaux


@pytest.mark.parametrize("ref", [np.zeros(512, np.float32), np.ones(512, np.float32),
                                 np.full(512, np.nan, np.float32), np.ones(128, np.float32)])
def test_reference_invalide_jamais_enregistree(contexte, donnees, ref):
    avant = dict(etudiant(donnees, "e1"))
    with pytest.raises(ApiError):
        EnrolementVisage(contexte, Preparation(ref)).enroler(ADMIN, "e1", [photo()])
    assert etudiant(donnees, "e1") == avant


@pytest.mark.parametrize("uid,status,code", [
    ("inconnu", 404, "introuvable"),
    ("p1", 422, "validation_echouee"),   # pas un étudiant
    ("e23", 422, "validation_echouee"),  # compte désactivé
])
def test_controles_avant_calcul(contexte, uid, status, code):
    prep = Preparation()
    with pytest.raises(ApiError) as exc:
        EnrolementVisage(contexte, prep).enroler(ADMIN, uid, [photo()])
    assert (exc.value.status_code, exc.value.code) == (status, code)
    assert prep.appels == 0


@pytest.mark.parametrize("demandeur", [PROF, replace(ADMIN, actif=False)])
def test_reserve_aux_administrateurs(contexte, donnees, demandeur):
    prep = Preparation()
    with pytest.raises(ApiError) as exc:
        EnrolementVisage(contexte, prep).enroler(demandeur, "e22", [photo()])
    assert exc.value.status_code == 403 and prep.appels == 0
    assert etudiant(donnees, "e22")["enrole_visage"] is False


def test_compte_desactive_pendant_le_calcul(contexte, donnees):
    """L'état est revérifié juste avant l'écriture."""
    def desactiver():
        donnees["utilisateurs"]["e22"]["actif"] = False

    with pytest.raises(ApiError):
        EnrolementVisage(contexte, Preparation(effet=desactiver)).enroler(ADMIN, "e22", [photo()])
    e = etudiant(donnees, "e22")
    assert e["enrole_visage"] is False and e["embedding_visage"] is None
    assert journaux(donnees) == []


def test_revocation(contexte, donnees):
    EnrolementVisage(contexte).revoquer(ADMIN, "e1")
    e = etudiant(donnees, "e1")
    assert e["embedding_visage"] is None and e["enrole_visage"] is False
    assert e["consentement_biometrique"] is False and e["consentement_le"] is None
    assert journaux(donnees)[0]["action"] == "enrolement.visage.revoque"
    with pytest.raises(ApiError) as exc:
        EnrolementVisage(contexte).revoquer(PROF, "e1")
    assert exc.value.status_code == 403
    with pytest.raises(ApiError) as exc:
        EnrolementVisage(contexte).revoquer(ADMIN, "p1")
    assert exc.value.status_code == 404


# ------------------------------------------------------------ à travers l'API

class IAEnrolement:
    """Branchement minimal, comme le fera la personne 3 dans ServiceVisage."""

    def __init__(self, enrolement):
        self.enrolement = enrolement

    def enroler_visage(self, demandeur, etudiant_id, photos):
        return self.enrolement.enroler(demandeur, etudiant_id, photos)


def _photos(n):
    return [("photos", (f"{i}.jpg", b"x" * 10, "image/jpeg")) for i in range(n)]


def test_route_enrolement(app, client, contexte, donnees):
    app.state.services.ia = IAEnrolement(EnrolementVisage(contexte, Preparation()))

    r = client.post("/api/enrolement/visage", headers=A, files=_photos(2), data={"etudiant_id": "e22"})
    assert (r.status_code, r.json()["code"]) == (422, "consentement_requis")
    assert etudiant(donnees, "e22")["enrole_visage"] is False

    r = client.post("/api/enrolement/visage", headers=A, files=_photos(2),
                    data={"etudiant_id": "e22", "consentement": "true"})
    assert r.status_code == 200, r.text
    assert r.json() == {"etudiant_id": "e22", "modalite": "visage", "enrole": True,
                        "nb_echantillons": 2, "qualite": None}

    u = client.get("/api/utilisateurs/e22", headers=A)
    assert u.json()["enrole_visage"] is True and "embedding" not in u.text
    assert "Enrôlement facial" in client.get("/api/admin/journaux", headers=A).text


def test_route_erreur_detection(app, client, contexte):
    app.state.services.ia = IAEnrolement(EnrolementVisage(
        contexte, Preparation(erreur=ApiError(422, "plusieurs_visages", "Un seul visage par photo."))))
    r = client.post("/api/enrolement/visage", headers=A, files=_photos(1),
                    data={"etudiant_id": "e22", "consentement": "true"})
    assert r.status_code == 422 and r.json() == {"code": "plusieurs_visages",
                                                  "message": "Un seul visage par photo."}


# ------------------------------------------------------------ vrai Firestore

@pytest.mark.skipif(not os.environ.get("FIRESTORE_EMULATOR_HOST"), reason="émulateur Firestore non lancé")
def test_enregistrement_firestore():
    import firebase_admin
    from firebase_admin import firestore

    from app.config import AuthMode, DataBackend, Settings
    from app.firebase import init_firebase
    from app.repositories.comptes import MemoireComptes
    from app.repositories.depot import FirestoreDepot
    from app.services.metier import Contexte

    settings = Settings(_env_file=None, auth_mode=AuthMode.firebase, data_backend=DataBackend.firestore)
    try:
        app_fb = firebase_admin.get_app()
    except ValueError:
        app_fb = init_firebase(settings)
    db = firestore.client(app_fb)
    db.collection("utilisateurs").document("p2-test").set(
        {"prenom": "Test", "nom": "P2", "role": "etudiant", "actif": True})
    db.collection("etudiants").document("p2-test").set(
        {"utilisateur_id": "p2-test", "consentement_biometrique": False, "consentement_le": None,
         "enrole_visage": False, "enrole_visage_le": None, "embedding_visage": None})
    try:
        ctx = Contexte(depot=FirestoreDepot(db), comptes=MemoireComptes({}))
        out = EnrolementVisage(ctx, Preparation(unitaire(4))).enroler(ADMIN, "p2-test", [photo()])
        assert out.enrole is True
        doc = db.collection("etudiants").document("p2-test").get().to_dict()
        assert len(doc["embedding_visage"]) == 512 and doc["embedding_visage"][4] == 1.0
        assert doc["enrole_visage"] is True and doc["consentement_biometrique"] is True

        EnrolementVisage(ctx).revoquer(ADMIN, "p2-test")
        doc = db.collection("etudiants").document("p2-test").get().to_dict()
        assert doc["embedding_visage"] is None and doc["enrole_visage"] is False
    finally:
        db.collection("utilisateurs").document("p2-test").delete()
        db.collection("etudiants").document("p2-test").delete()
