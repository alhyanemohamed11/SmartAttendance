"""Comportement des routes (P2) : délégation aux services, validation des
entrées, garanties du contrat. Les services métier sont simulés."""

import pytest
from fastapi.testclient import TestClient

from app.auth.tokens import DevTokenVerifier
from app.main import create_app
from app.repositories.profils import MemoireProfilRepository
from app.routers import ia as routes_ia
from app.services import Services

from .conftest import bearer

SEANCE = {
    "id": "s1", "module_id": "sit203", "module": "Programmation mobile",
    "groupe_id": "sit2-g1", "groupe": "SIT2 – G1", "professeur_id": "p1",
    "professeur": "Pr. K. Benjelloun", "salle": "Salle B12",
    "debut": "2026-12-11T08:30:00Z", "fin": "2026-12-11T10:15:00Z",
    "effectif": 24, "presents": None, "mode": None, "validee": False,
}
ABSENCE = {
    "id": "s2__e1", "seance_id": "s2", "module": "Cryptographie",
    "professeur": "Pr. K. Benjelloun", "salle": "Salle B12",
    "debut": "2026-12-05T10:30:00Z", "fin": "2026-12-05T12:15:00Z",
    "mode": "visage", "statut": "non_justifiee", "score": 1.18, "reclamation_id": None,
    "etudiant": {"id": "e1", "prenom": "Yasmine", "nom": "El Idrissi", "matricule": "SIT24-001"},
}
PARAMETRES = {
    "seuil_bas": 0.9, "seuil_haut": 1.1, "voix_seuil_present": 0.75,
    "voix_seuil_verifier": 0.55, "poids_visage": 0.6, "poids_voix": 0.4, "seuil_absences": 4,
}


class Espion:
    """Service factice : enregistre les appels et renvoie une valeur fixe."""

    def __init__(self, **reponses):
        self.reponses = reponses
        self.appels: list[tuple[str, tuple, dict]] = []

    def __getattr__(self, nom):
        if nom.startswith("_") or nom not in self.reponses:
            raise AttributeError(nom)

        def methode(*args, **kwargs):
            self.appels.append((nom, args, kwargs))
            return self.reponses[nom]

        return methode


@pytest.fixture
def services() -> Services:
    return Services()


@pytest.fixture
def c(settings, donnees, services) -> TestClient:
    app = create_app(settings, token_verifier=DevTokenVerifier(),
                     profils=MemoireProfilRepository(donnees), services=services)
    return TestClient(app, raise_server_exceptions=False)


def _erreur(r, status, code):
    assert r.status_code == status, r.text
    assert set(r.json()) == {"code", "message"}
    assert r.json()["code"] == code


# ------------------------------------------------------- Service non branché

def test_service_non_branche_501(c):
    _erreur(c.get("/api/filieres", headers=bearer("e1")), 501, "non_implemente")


# ---------------------------------------------- Délégation et pagination

def test_delegation_avec_pagination_et_filtres(c, services):
    services.referentiel = Espion(groupes=[])
    r = c.get("/api/groupes?filiere_id=sit&limit=20&offset=40", headers=bearer("p1"))
    assert r.status_code == 200 and r.json() == []
    nom, (demandeur,), kwargs = services.referentiel.appels[0]
    assert nom == "groupes" and demandeur.id == "p1"
    assert kwargs["filiere_id"] == "sit"
    assert (kwargs["pagination"].limit, kwargs["pagination"].offset) == (20, 40)


def test_pagination_par_defaut(c, services):
    services.seances = Espion(lister=[SEANCE])
    r = c.get("/api/seances?date=2026-12-11&statut=validee", headers=bearer("p1"))
    assert r.status_code == 200 and r.json()[0]["debut"] == "2026-12-11T08:30:00Z"
    kwargs = services.seances.appels[0][2]
    assert (kwargs["pagination"].limit, kwargs["pagination"].offset) == (100, 0)
    assert str(kwargs["date"]) == "2026-12-11" and kwargs["statut"].value == "validee"


@pytest.mark.parametrize("query", ["limit=501", "limit=0", "offset=-1", "statut=inconnu", "date=11/12/2026"])
def test_parametres_de_liste_invalides(c, query):
    _erreur(c.get(f"/api/seances?{query}", headers=bearer("a1")), 422, "validation_echouee")


def test_reponse_hors_contrat_jamais_renvoyee(c, services):
    # Un service qui laisserait passer un champ Firestore (ex. embedding) :
    # la réponse est bloquée (500) au lieu de fuiter.
    fuite = {**SEANCE, "embedding_visage": [0.1] * 512}
    services.seances = Espion(detail=fuite)
    r = c.get("/api/seances/s1", headers=bearer("a1"))
    _erreur(r, 500, "erreur_interne")
    assert "embedding" not in r.text


# ---------------------------------------------------------- Utilisateurs

UTILISATEUR = {
    "id": "u9", "email": "n.alami@fstg.ac.ma", "prenom": "Nour", "nom": "Alami",
    "role": "etudiant", "actif": True, "detail": "SIT2 – G1 · SIT24-099",
    "departement": None, "avatar_index": 3, "groupe_id": "sit2-g1",
    "matricule": "SIT24-099", "enrole_visage": False, "enrole_voix": False,
}
CREATION = {"email": "n.alami@fstg.ac.ma", "prenom": "Nour", "nom": "Alami",
            "role": "etudiant", "matricule": "SIT24-099", "groupe_id": "sit2-g1"}


@pytest.mark.parametrize("genere", [True, False])
def test_mot_de_passe_temporaire_seulement_si_genere(c, services, genere):
    from app.schemas.utilisateurs import UtilisateurCree

    cree = UtilisateurCree(**UTILISATEUR, **({"mot_de_passe_temporaire": "Xy7!pQ2r"} if genere else {}))
    services.utilisateurs = Espion(creer=cree)
    r = c.post("/api/utilisateurs", json=CREATION, headers=bearer("a1"))
    assert r.status_code == 201
    assert ("mot_de_passe_temporaire" in r.json()) is genere
    assert r.json()["departement"] is None  # les autres champs nuls restent


@pytest.mark.parametrize("modif", [
    {"role": "etudiant", "matricule": None},
    {"role": "professeur", "departement": None, "matricule": None, "groupe_id": None},
    {"email": "pas-un-email"},
    {"mot_de_passe_initial": "court"},
])
def test_creation_utilisateur_invalide(c, modif):
    corps = {**CREATION, **modif}
    _erreur(c.post("/api/utilisateurs", json=corps, headers=bearer("a1")), 422, "validation_echouee")


def test_email_non_modifiable(c):
    r = c.patch("/api/utilisateurs/u9", json={"email": "x@y.ma"}, headers=bearer("a1"))
    _erreur(r, 422, "validation_echouee")


def test_desactivation_204(c, services):
    services.utilisateurs = Espion(desactiver=None)
    r = c.delete("/api/utilisateurs/u9", headers=bearer("a1"))
    assert r.status_code == 204 and r.content == b""


# ------------------------------------------------------------ Référentiel

def test_code_non_modifiable(c):
    _erreur(c.patch("/api/modules/sit201", json={"code": "X"}, headers=bearer("a1")),
            422, "validation_echouee")


def test_creation_module_201(c, services):
    module = {"id": "sit201", "code": "SIT201", "libelle": "Cryptographie",
              "filiere_id": "sit", "filiere": "Sécurité IT", "heures": 42}
    services.referentiel = Espion(creer_module=module)
    corps = {"code": "SIT201", "libelle": "Cryptographie", "filiere_id": "sit", "heures": 42}
    r = c.post("/api/modules", json=corps, headers=bearer("a1"))
    assert r.status_code == 201 and r.json() == module


# ---------------------------------------------------------------- Séances

@pytest.mark.parametrize("dates", [
    {"debut": "2026-12-14T14:30:00", "fin": "2026-12-14T16:15:00"},       # sans fuseau
    {"debut": "2026-12-14T16:15:00Z", "fin": "2026-12-14T14:30:00Z"},     # fin avant début
])
def test_creation_seance_dates_invalides(c, dates):
    corps = {"module_id": "sit202", "groupe_id": "sit2-g2", "salle": "Amphi 3", **dates}
    _erreur(c.post("/api/seances", json=corps, headers=bearer("p1")), 422, "validation_echouee")


def test_dates_converties_en_utc(c, services):
    services.seances = Espion(creer=SEANCE)
    corps = {"module_id": "sit203", "groupe_id": "sit2-g1", "salle": "B12",
             "debut": "2026-12-11T09:30:00+01:00", "fin": "2026-12-11T11:15:00+01:00"}
    assert c.post("/api/seances", json=corps, headers=bearer("p1")).status_code == 201
    donnees = services.seances.appels[0][1][1]
    assert donnees.debut.isoformat() == "2026-12-11T08:30:00+00:00"


def test_validation_statut_non_final(c, services):
    services.seances = Espion(valider={})
    corps = {"seance_id": "s2", "mode": "visage", "statuts": [
        {"etudiant_id": "e1", "statut": "present", "score": 0.52},
        {"etudiant_id": "e2", "statut": "a_verifier", "score": 1.02},
    ]}
    _erreur(c.post("/api/absences/valider", json=corps, headers=bearer("p1")), 422, "statut_non_final")
    assert services.seances.appels == []  # le service n'est pas appelé


def test_validation_definitive_transmise(c, services):
    resultat = {"seance": {**SEANCE, "validee": True, "presents": 1, "mode": "manuel"},
                "presents": 1, "absents": 1, "absences_creees": 1, "notifications_envoyees": 1}
    services.seances = Espion(valider=resultat)
    corps = {"seance_id": "s1", "mode": "manuel", "statuts": [
        {"etudiant_id": "e1", "statut": "present"}, {"etudiant_id": "e2", "statut": "absent"}]}
    r = c.post("/api/absences/valider", json=corps, headers=bearer("p1"))
    assert r.status_code == 200 and r.json()["absences_creees"] == 1


# --------------------------------------------------------------- Absences

def test_etudiant_ne_recoit_pas_le_bloc_etudiant(c, services):
    services.absences = Espion(lister=[ABSENCE], detail=ABSENCE)
    for url in ("/api/absences", "/api/absences/s2__e1"):
        corps = c.get(url, headers=bearer("e1")).json()
        absence = corps[0] if isinstance(corps, list) else corps
        assert "etudiant" not in absence
        assert absence["reclamation_id"] is None  # les autres nuls restent


def test_admin_recoit_le_bloc_etudiant(c, services):
    services.absences = Espion(lister=[ABSENCE])
    assert c.get("/api/absences", headers=bearer("a1")).json()[0]["etudiant"]["id"] == "e1"


# ----------------------------------------------------- Paramètres, notifications

@pytest.mark.parametrize("modif", [
    {"seuil_bas": 1.2},                                   # bas ≥ haut
    {"seuil_haut": 1.6},                                  # haut > 1,5
    {"voix_seuil_verifier": 0.8},                         # vérifier ≥ présent
    {"poids_visage": 0.7},                                # somme ≠ 1
    {"seuil_absences": 0},
])
def test_parametres_invalides(c, modif):
    r = c.put("/api/parametres", json={**PARAMETRES, **modif}, headers=bearer("a1"))
    _erreur(r, 422, "validation_echouee")


def test_parametres_valides(c, services):
    services.parametres = Espion(enregistrer=PARAMETRES)
    assert c.put("/api/parametres", json=PARAMETRES, headers=bearer("a1")).json() == PARAMETRES


def test_lire_notification_204(c, services):
    services.notifications = Espion(lire=None, lire_tout=None)
    assert c.post("/api/notifications/n1/lire", headers=bearer("e1")).status_code == 204
    assert c.post("/api/notifications/lire-tout", headers=bearer("e1")).status_code == 204
    assert [a[0] for a in services.notifications.appels] == ["lire", "lire_tout"]


# --------------------------------------------------------------------- IA

def _photos(n=1, type_mime="image/jpeg", nom="p.jpg", taille=10):
    return [("photos", (f"{i}{nom}", b"x" * taille, type_mime)) for i in range(n)]


def _video(type_mime="video/mp4", nom="appel.mp4", taille=32):
    contenu = b"\x00\x00\x00\x18ftypisom" + b"x" * max(0, taille - 12)
    return {"video": (nom, contenu, type_mime)}


def test_ia_indisponible_par_defaut_503(c):
    r = c.post("/api/reconnaissance", data={"seance_id": "s1"}, files=_video(), headers=bearer("p1"))
    _erreur(r, 503, "service_ia_indisponible")


def test_enrolement_sans_consentement(c):
    r = c.post("/api/enrolement/visage", data={"etudiant_id": "e1"}, files=_photos(), headers=bearer("a1"))
    _erreur(r, 422, "consentement_requis")


def test_trop_de_photos(c):
    r = c.post("/api/enrolement/visage", data={"etudiant_id": "e1", "consentement": "true"}, files=_photos(6), headers=bearer("a1"))
    _erreur(r, 422, "validation_echouee")


def test_type_de_fichier_refuse(c):
    r = c.post("/api/reconnaissance", data={"seance_id": "s1"},
               files=_video(type_mime="application/pdf", nom="doc.pdf"), headers=bearer("p1"))
    _erreur(r, 415, "type_media_invalide")


def test_fichier_trop_volumineux(c, monkeypatch):
    monkeypatch.setattr(routes_ia, "VIDEO_MAX", 100)
    r = c.post("/api/reconnaissance", data={"seance_id": "s1"},
               files=_video(taille=101), headers=bearer("p1"))
    _erreur(r, 413, "fichier_trop_volumineux")


def test_video_transmise_au_service(c, services):
    reponse = {"seance_id": "s1", "mode": "visage", "metrique": "distance_euclidienne",
               "seuils": {"bas": 0.9, "haut": 1.1}, "nb_photos": 2, "nb_visages_detectes": 1,
               "resultats": [{"etudiant_id": "e1", "statut": "present", "score": 0.52}]}
    services.ia = Espion(reconnaitre=reponse)
    r = c.post("/api/reconnaissance", data={"seance_id": "s1"}, files=_video(), headers=bearer("p1"))
    assert r.status_code == 200 and r.json() == reponse
    _, (prof, seance_id, fichier), _ = services.ia.appels[0]
    assert (prof.id, seance_id) == ("p1", "s1")
    assert fichier.nom == "appel.mp4"
    assert fichier.type_mime == "video/mp4"
    assert fichier.contenu == _video()["video"][1]


def test_l_ia_ne_propose_jamais_absent(c, services):
    reponse = {"seance_id": "s1", "mode": "visage", "metrique": "distance_euclidienne",
               "seuils": {"bas": 0.9, "haut": 1.1},
               "resultats": [{"etudiant_id": "e1", "statut": "absent", "score": None}]}
    services.ia = Espion(reconnaitre=reponse)
    r = c.post("/api/reconnaissance", data={"seance_id": "s1"}, files=_video(), headers=bearer("p1"))
    _erreur(r, 500, "erreur_interne")
