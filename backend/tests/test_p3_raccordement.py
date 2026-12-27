"""Personne 3 — raccordement du service facial dans `create_app`.

L'application construite sans services injectés (comme `uvicorn`) doit
utiliser `ServiceVisage` sur les mêmes données que les services métier,
garder le mode combiné indisponible et respecter `IA_FORCE_UNAVAILABLE`.
"""

import pytest
from fastapi.testclient import TestClient

from app.ai.service import ServiceIA
from app.config import AuthMode, DataBackend, Settings
from app.main import create_app
from app.services.registre import IAIndisponible

from .conftest import bearer

P1 = bearer("p1")
MP4 = {"video": ("salle.mp4", b"\x00\x00\x00\x18ftypmp42" + b"\x00" * 64, "video/mp4")}
AUDIO = {"audios": ("a.wav", b"RIFF" + b"\x00" * 64, "audio/wav")}


def _app(**options):
    settings = Settings(_env_file=None, auth_mode=AuthMode.dev, data_backend=DataBackend.memoire,
                        **options)
    return create_app(settings)


def _seance(app, **egal):
    depot = app.state.services.seances.depot
    seances = depot.lister("seances", professeur_id="p1", **egal)
    assert seances, egal
    return seances[0][0]


@pytest.fixture
def app():
    return _app()


@pytest.fixture
def client(app):
    return TestClient(app, raise_server_exceptions=False)


def test_service_facial_branche(app):
    ia = app.state.services.ia
    assert isinstance(ia, ServiceIA)
    # Même contexte que les services métier : mêmes données.
    assert ia.service_visage.ctx.depot is app.state.services.seances.depot


def test_route_atteint_le_service_facial(app, client):
    """Les contrôles de ServiceVisage s'appliquent (avant tout calcul IA)."""
    r = client.post("/api/reconnaissance", headers=P1, files=MP4,
                    data={"seance_id": _seance(app, statut="validee")})
    assert (r.status_code, r.json()["code"]) == (409, "seance_deja_validee")
    r = client.post("/api/reconnaissance", headers=P1, files=MP4, data={"seance_id": "n-existe-pas"})
    assert (r.status_code, r.json()["code"]) == (404, "introuvable")


def test_vocal_est_branche(app, client, monkeypatch):
    from app.ai import voix

    def audio_refuse(contenu):
        raise voix.AudioInvalide("audio inexploitable")

    monkeypatch.setattr(voix, "extraire_embedding", audio_refuse)
    r = client.post("/api/reconnaissance/voix", headers=P1, files=AUDIO,
                    data={"seance_id": _seance(app, statut="planifiee")})
    assert (r.status_code, r.json()["code"]) == (422, "validation_echouee")


def test_appel_vocal_reconnait_sans_enrolement_facial(app, client, monkeypatch):
    """La référence vocale suffit, même si l'étudiant n'a aucune référence faciale."""
    import numpy as np
    from app.ai import voix
    from app.repositories.depot import Lot

    depot = app.state.services.ia.service_voix.ctx.depot
    etudiant = depot.lire("etudiants", "e1")
    assert etudiant is not None
    lot = Lot()
    lot.maj("etudiants", "e1", {
        "enrole_visage": False,
        "embedding_visage": None,
        "consentement_biometrique": False,
        "consentement_le": None,
    })
    reference = np.zeros(192, dtype=np.float32)
    reference[0] = 1.0
    lot.ecrire("empreintes_voix", "e1", {
        "etudiant_id": "e1", "embedding": reference.tolist(),
    })
    depot.appliquer(lot)
    monkeypatch.setattr(voix, "extraire_embedding", lambda _: reference)

    seance = next(
        sid for sid, doc in depot.lister("seances", statut="planifiee")
        if doc["groupe_id"] == etudiant["groupe_id"]
    )
    r = client.post("/api/reconnaissance/voix", headers=P1, files=AUDIO,
                    data={"seance_id": seance})

    assert r.status_code == 200, r.text
    resultat = next(x for x in r.json()["resultats"] if x["etudiant_id"] == "e1")
    assert resultat["statut"] == "present"


def test_enrolement_vocal_exige_toujours_le_consentement(client):
    r = client.post("/api/enrolement/voix", headers=bearer("a1"), files=AUDIO,
                    data={"etudiant_id": "e1"})
    assert (r.status_code, r.json()["code"]) == (422, "consentement_requis")


def test_enrolement_vocal_reussi_sans_visage(app, client, monkeypatch):
    import numpy as np
    from app.ai import voix
    from app.repositories.depot import Lot

    depot = app.state.services.ia.service_voix.ctx.depot
    lot = Lot()
    lot.maj("etudiants", "e1", {
        "enrole_visage": False,
        "embedding_visage": None,
        "consentement_biometrique": False,
        "consentement_le": None,
    })
    depot.appliquer(lot)
    reference = np.zeros(192, dtype=np.float32)
    reference[0] = 1.0
    monkeypatch.setattr(voix, "extraire_embedding", lambda _: reference)
    audios = [
        ("audios", (f"voix-{i}.wav", b"RIFF" + bytes([i]) * 64, "audio/wav"))
        for i in range(3)
    ]

    r = client.post("/api/enrolement/voix", headers=bearer("a1"), files=audios,
                    data={"etudiant_id": "e1", "consentement": "true"})

    assert r.status_code == 200, r.text
    assert r.json()["modalite"] == "voix" and r.json()["enrole"] is True
    assert depot.lire("etudiants", "e1")["enrole_visage"] is False
    assert depot.lire("empreintes_voix", "e1") is not None


def test_revoquer_route_vocale_est_reservee_a_l_admin(app, client):
    from app.repositories.depot import Lot

    depot = app.state.services.ia.service_voix.ctx.depot
    lot = Lot()
    lot.ecrire("empreintes_voix", "e1", {
        "etudiant_id": "e1", "embedding": [0.0] * 192,
    })
    depot.appliquer(lot)
    r = client.delete("/api/enrolement/voix/e1", headers=bearer("p1"))
    assert (r.status_code, r.json()["code"]) == (403, "acces_refuse")
    assert depot.lire("empreintes_voix", "e1") is not None


def test_admin_peut_revoquer_route_vocale(app, client):
    from app.repositories.depot import Lot

    depot = app.state.services.ia.service_voix.ctx.depot
    lot = Lot()
    lot.ecrire("empreintes_voix", "e1", {
        "etudiant_id": "e1", "embedding": [0.0] * 192,
    })
    depot.appliquer(lot)
    r = client.delete("/api/enrolement/voix/e1", headers=bearer("a1"))
    assert r.status_code == 204
    assert depot.lire("empreintes_voix", "e1") is None

def test_appel_manuel_toujours_disponible(app, client):
    r = client.get(f"/api/seances/{_seance(app, statut='planifiee')}/appel", headers=P1)
    assert r.status_code == 200, r.text


def test_ia_force_unavailable():
    app = _app(ia_force_unavailable=True)
    assert isinstance(app.state.services.ia, IAIndisponible)
    client = TestClient(app, raise_server_exceptions=False)
    r = client.post("/api/reconnaissance", headers=P1, files=MP4,
                    data={"seance_id": _seance(app, statut="planifiee")})
    assert (r.status_code, r.json()["code"]) == (503, "service_ia_indisponible")
