"""Personne 3 — intégration faciale (`app/ai/service_visage.py`).

Le pipeline est testé à travers la vraie route `POST /api/reconnaissance`
et les vraies données de démonstration en mémoire. Les étapes lourdes
(OpenCV, MTCNN, FaceNet) sont remplacées par des fonctions simples qui
produisent des embeddings contrôlés ; la comparaison (`comparer`) est la
vraie.
"""

import math

import numpy as np
import pytest

from app.ai.service import ServiceIA
from app.ai.service_visage import ServiceVisage
from app.ai.types import Observation
from app.errors import ApiError
from app.schemas.communs import Modalite
from app.schemas.ia import EnrolementOut

from .conftest import bearer

P1 = bearer("p1")
A = bearer("a1")
CRYPTO = "20261209-sit201-sit2-g1"   # p1, sit2-g1, à faire
VALIDEE = "20261116-sit201-sit2-g1"  # p1, déjà validée
AUTRE_PROF = "20261210-sit202-sit2-g2"  # p3, à faire
DIM = 512

# En-tête MP4 minimal accepté par la route (le décodage réel est simulé).
MP4 = b"\x00\x00\x00\x18ftypmp42" + b"\x00" * 64


# ------------------------------------------------------------ outils

@pytest.fixture(scope="module")
def base():
    q, _ = np.linalg.qr(np.random.default_rng(1).normal(size=(DIM, 40)))
    return [q[:, k].astype(np.float32) for k in range(40)]


def a_distance(ref, d, u):
    t = 2 * math.asin(d / 2)
    v = math.cos(t) * ref.astype(np.float64) + math.sin(t) * u.astype(np.float64)
    return (v / np.linalg.norm(v)).astype(np.float32)


class Pipeline:
    """Faux pipeline : `scenario[f]` = embeddings des visages de la frame f."""

    def __init__(self, scenario, erreur=None):
        self.scenario = scenario
        self.erreur = erreur
        self.video_recue = None

    def frames(self, contenu):
        self.video_recue = contenu
        return iter(range(len(self.scenario)))

    def detecter(self, frame):
        return [(frame, i, emb) for i, emb in enumerate(self.scenario[frame])]

    def extraire(self, visages):
        if self.erreur:
            raise self.erreur
        return [Observation(photo_index=f, visage_index=i, embedding=e) for f, i, e in visages]


def brancher(app, contexte, pipeline):
    app.state.services.ia = ServiceIA(ServiceVisage(
        contexte, frames=pipeline.frames, detecter=pipeline.detecter, extraire=pipeline.extraire,
    ))


def enroler(donnees, uid, emb, consentement=True):
    e = donnees["etudiants"][uid]
    e.update(embedding_visage=emb.astype(float).tolist(), enrole_visage=True,
             consentement_biometrique=consentement)


def appeler(client, seance_id=CRYPTO, headers=P1):
    return client.post("/api/reconnaissance", headers=headers, data={"seance_id": seance_id},
                       files={"video": ("salle.mp4", MP4, "video/mp4")})


def resultats(r):
    return {x["etudiant_id"]: x for x in r.json()["resultats"]}


# ------------------------------------------------------------ succès

def test_reconnaissance_complete(app, client, contexte, donnees, base):
    enroler(donnees, "e1", base[0])
    enroler(donnees, "e2", base[1])
    p = Pipeline([
        [a_distance(base[0], 0.50, base[10])],
        [a_distance(base[1], 1.00, base[11]), base[30]],  # e2 incertain + inconnu
    ])
    brancher(app, contexte, p)

    r = appeler(client)
    assert r.status_code == 200, r.text
    corps = r.json()
    assert corps["seance_id"] == CRYPTO and corps["mode"] == "visage"
    assert corps["metrique"] == "distance_euclidienne"
    assert corps["seuils"] == {"bas": 0.9, "haut": 1.1}
    assert corps["nb_photos"] == 2 and corps["nb_visages_detectes"] == 3
    assert p.video_recue == MP4

    res = resultats(r)
    assert res["e1"]["statut"] == "present" and res["e1"]["score"] == pytest.approx(0.5, abs=1e-3)
    assert res["e2"]["statut"] == "a_verifier"
    autres = [x for uid, x in res.items() if uid not in {"e1", "e2"}]
    assert autres and all(x["statut"] == "non_reconnu" and x["score"] is None for x in autres)
    assert "absent" not in {x["statut"] for x in res.values()}
    assert "embedding" not in r.text


def test_une_entree_par_etudiant_actif_du_groupe(app, client, contexte, donnees, base):
    brancher(app, contexte, Pipeline([[base[0]]]))
    actifs = {uid for uid, e in donnees["etudiants"].items()
              if e["groupe_id"] == "sit2-g1" and donnees["utilisateurs"][uid].get("actif")}
    r = appeler(client)
    assert r.status_code == 200, r.text
    ids = [x["etudiant_id"] for x in r.json()["resultats"]]
    assert len(ids) == len(set(ids)) and set(ids) == actifs


def test_etudiant_desactive_exclu(app, client, contexte, donnees, base):
    enroler(donnees, "e2", base[1])
    donnees["utilisateurs"]["e2"]["actif"] = False
    brancher(app, contexte, Pipeline([[a_distance(base[1], 0.4, base[10])]]))
    r = appeler(client)
    assert r.status_code == 200 and "e2" not in resultats(r)


def test_reference_sans_consentement_ignoree(app, client, contexte, donnees, base):
    enroler(donnees, "e1", base[0], consentement=False)
    brancher(app, contexte, Pipeline([[a_distance(base[0], 0.3, base[10])]]))
    assert resultats(appeler(client))["e1"]["statut"] == "non_reconnu"


def test_references_de_demonstration_invalides(app, client, contexte, base):
    """Les données de démo ont des embeddings nuls : personne n'est reconnu."""
    brancher(app, contexte, Pipeline([[base[0]]]))
    r = appeler(client)
    assert r.status_code == 200
    assert {x["statut"] for x in r.json()["resultats"]} == {"non_reconnu"}


def test_seuils_lus_dans_les_parametres(app, client, contexte, donnees, base):
    donnees.setdefault("parametres", {})["application"] = {"seuil_bas": 0.6, "seuil_haut": 0.8}
    enroler(donnees, "e1", base[0])
    brancher(app, contexte, Pipeline([[a_distance(base[0], 0.7, base[10])]]))
    r = appeler(client)
    assert r.json()["seuils"] == {"bas": 0.6, "haut": 0.8}
    assert resultats(r)["e1"]["statut"] == "a_verifier"


def test_aucune_ecriture(app, client, contexte, donnees, base):
    enroler(donnees, "e1", base[0])
    seance_avant = dict(donnees["seances"][CRYPTO])
    absences_avant = set(donnees["absences"])
    brancher(app, contexte, Pipeline([[a_distance(base[0], 0.5, base[10])]]))
    assert appeler(client).status_code == 200
    assert donnees["seances"][CRYPTO] == seance_avant
    assert set(donnees["absences"]) == absences_avant


# ------------------------------------------------------------ autorisations et séance

def test_admin_refuse(app, client, contexte, base):
    brancher(app, contexte, Pipeline([[base[0]]]))
    r = appeler(client, headers=A)
    assert (r.status_code, r.json()["code"]) == (403, "acces_refuse")


def test_seance_d_un_autre_professeur(app, client, contexte, base):
    brancher(app, contexte, Pipeline([[base[0]]]))
    r = appeler(client, seance_id=AUTRE_PROF)
    assert (r.status_code, r.json()["code"]) == (403, "acces_refuse")


def test_seance_introuvable(app, client, contexte, base):
    brancher(app, contexte, Pipeline([[base[0]]]))
    r = appeler(client, seance_id="n-existe-pas")
    assert (r.status_code, r.json()["code"]) == (404, "introuvable")


def test_seance_deja_validee(app, client, contexte, base):
    p = Pipeline([[base[0]]])
    brancher(app, contexte, p)
    r = appeler(client, seance_id=VALIDEE)
    assert (r.status_code, r.json()["code"]) == (409, "seance_deja_validee")
    assert p.video_recue is None  # la vidéo n'est même pas décodée


# ------------------------------------------------------------ erreurs

def test_service_sans_contexte_503(app, client):
    app.state.services.ia = ServiceIA(ServiceVisage())
    r = appeler(client)
    assert (r.status_code, r.json()["code"]) == (503, "service_ia_indisponible")


def test_moteur_indisponible_503(app, client, contexte, base):
    brancher(app, contexte, Pipeline([[base[0]]], erreur=ImportError("torch absent")))
    r = appeler(client)
    assert (r.status_code, r.json()["code"]) == (503, "service_ia_indisponible")
    assert "torch" not in r.text  # pas de détail technique exposé


def test_erreur_metier_du_pipeline_conservee(app, client, contexte, base):
    brancher(app, contexte, Pipeline([[base[0]]], erreur=ApiError(422, "validation_echouee", "Frame invalide.")))
    r = appeler(client)
    assert r.status_code == 422 and r.json() == {"code": "validation_echouee", "message": "Frame invalide."}


def test_video_sans_frame(app, client, contexte):
    brancher(app, contexte, Pipeline([]))
    r = appeler(client)
    assert (r.status_code, r.json()["code"]) == (422, "video_invalide")


def test_seuils_invalides_503(app, client, contexte, donnees, base):
    """Paramètres incohérents en base : signalés, jamais appliqués."""
    donnees.setdefault("parametres", {})["application"] = {"seuil_bas": 1.2, "seuil_haut": 1.0}
    brancher(app, contexte, Pipeline([[base[0]]]))
    r = appeler(client)
    assert (r.status_code, r.json()["code"]) == (503, "service_ia_indisponible")


# ------------------------------------------------------------ enrôlement délégué à la personne 2

class FauxEnrolement:
    appels = []

    def __init__(self, ctx, erreur=None):
        self.ctx = ctx
        self.erreur = erreur

    def enroler(self, demandeur, etudiant_id, photos):
        if self.erreur:
            raise self.erreur
        FauxEnrolement.appels.append((demandeur.id, etudiant_id, len(photos)))
        return EnrolementOut(etudiant_id=etudiant_id, modalite=Modalite.visage, enrole=True,
                             nb_echantillons=len(photos))


PHOTO = ("p.jpg", b"\xff\xd8\xff" + b"\x00" * 32, "image/jpeg")


def test_enrolement_delegue(app, client, contexte):
    FauxEnrolement.appels.clear()
    app.state.services.ia = ServiceIA(ServiceVisage(contexte, enrolement=FauxEnrolement))
    r = client.post("/api/enrolement/visage", headers=A, files=[("photos", PHOTO), ("photos", PHOTO)],
                    data={"etudiant_id": "e22", "consentement": "true"})
    assert r.status_code == 200, r.text
    assert r.json()["enrole"] is True and r.json()["nb_echantillons"] == 2
    assert FauxEnrolement.appels == [("a1", "e22", 2)]


def test_enrolement_moteur_indisponible(app, client, contexte):
    app.state.services.ia = ServiceIA(ServiceVisage(
        contexte, enrolement=lambda ctx: FauxEnrolement(ctx, erreur=OSError("modèle introuvable"))))
    r = client.post("/api/enrolement/visage", headers=A, files=[("photos", PHOTO)],
                    data={"etudiant_id": "e22", "consentement": "true"})
    assert (r.status_code, r.json()["code"]) == (503, "service_ia_indisponible")


def test_enrolement_sans_contexte_503():
    with pytest.raises(ApiError) as e:
        ServiceVisage().enroler_visage(None, "e22", [])
    assert e.value.code == "service_ia_indisponible"
