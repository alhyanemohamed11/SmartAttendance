"""Aucun accès Firebase réel. Auth et Firestore sont simulés."""
import pytest

from .conftest import bearer

URL = "/api/utilisateurs/cible/definitif"
OK = URL + "?confirmer=true"
ADMIN = bearer("a1")


@pytest.fixture
def cible(donnees, contexte):
    donnees["utilisateurs"]["cible"] = dict(donnees["utilisateurs"]["e1"], actif=False)
    donnees["etudiants"]["cible"] = {"embedding_visage": [0.3]}
    donnees.setdefault("empreintes_voix", {})["cible"] = {"embedding": [0.1]}
    donnees.setdefault("notifications", {})["moi"] = {"utilisateur_id": "cible"}
    donnees["notifications"]["autre"] = {"utilisateur_id": "e1"}
    contexte.comptes.roles["cible"] = "etudiant"
    return donnees


@pytest.mark.parametrize("role", ["etudiant", "professeur", "admin"])
def test_effacement(client, cible, contexte, role):
    cible["utilisateurs"]["cible"].update(role=role, actif=role != "etudiant")
    if role == "professeur":
        cible["professeurs"]["cible"] = {}
    assert client.delete(OK, headers=ADMIN).status_code == 204
    assert "cible" not in contexte.comptes.roles
    for col in ("utilisateurs", "etudiants", "professeurs", "empreintes_voix"):
        assert "cible" not in cible[col]
    assert "moi" not in cible["notifications"] and "autre" in cible["notifications"]
    assert len(contexte.depot.lister("journaux", action="compte.supprime")) == 1
    assert client.delete(OK, headers=ADMIN).status_code == 404


def test_droits(client, cible, contexte):
    for uid in ("p1", "e1"):
        assert client.delete(OK, headers=bearer(uid)).status_code == 403
    assert client.delete(URL, headers=ADMIN).status_code == 409
    assert client.delete(OK.replace("cible", "a1"), headers=ADMIN).status_code == 409
    assert "cible" in contexte.comptes.roles
    assert "suppression_en_cours" not in cible["utilisateurs"]["cible"]


@pytest.mark.parametrize("role,col,champ", [
    ("etudiant", "absences", "etudiant_id"),
    ("etudiant", "reclamations", "etudiant_id"),
    ("etudiant", "seances", "brouillon"),
    ("professeur", "seances", "professeur_id"),
    ("professeur", "affectations", "professeur_id"),
    ("admin", "reclamations", "traitee_par"),
])
def test_protection(client, cible, contexte, role, col, champ):
    cible["utilisateurs"]["cible"].update(role=role, actif=True)
    cible.setdefault(col, {})["lien"] = {champ: {"cible": "present"} if champ == "brouillon" else "cible"}
    assert client.delete(OK, headers=ADMIN).status_code == 409
    assert "cible" in contexte.comptes.roles and cible["utilisateurs"]["cible"]["actif"]


@pytest.mark.parametrize("phase", ["auth", "firestore"])
def test_reprise(client, cible, contexte, monkeypatch, phase):
    initial = contexte.comptes.supprimer

    def panne(uid):
        if phase == "firestore":
            initial(uid)
        raise TimeoutError()

    monkeypatch.setattr(contexte.comptes, "supprimer", panne)
    assert client.delete(OK, headers=ADMIN).status_code == 503
    assert cible["utilisateurs"]["cible"]["suppression_en_cours"]
    assert not cible["utilisateurs"]["cible"]["actif"]
    monkeypatch.setattr(contexte.comptes, "supprimer", initial)
    assert client.delete(OK, headers=ADMIN).status_code == 204
    assert "cible" not in cible["utilisateurs"]
