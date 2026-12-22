"""Personne 2 — embeddings FaceNet et référence (modèle simulé).

Le vrai modèle est testé à part (`P2_MODELE_REEL=1`, voir la fin du fichier).
"""

import os
from unittest.mock import MagicMock, patch

import numpy as np
import pytest
import torch

from app.ai import embeddings
from app.ai.types import Observation, Visage
from app.errors import ApiError


class FauxModele:
    """Projection linéaire fixe 3×160×160 → 512, comme FaceNet non normalisé."""

    def __init__(self, sortie=None):
        g = torch.Generator().manual_seed(0)
        self.poids = torch.randn(3 * 160 * 160, 512, generator=g)
        self.sortie = sortie
        self.appels = 0

    def __call__(self, lot):
        self.appels += 1
        assert not torch.is_grad_enabled()  # inference_mode actif
        if self.sortie is not None:
            return self.sortie(lot)
        return lot.flatten(1) @ self.poids


def visage(graine=0, photo_index=0, visage_index=0, tenseur=None):
    g = torch.Generator().manual_seed(graine)
    t = torch.randn(3, 160, 160, generator=g) if tenseur is None else tenseur
    return Visage(photo_index, visage_index, (0, 0, 60, 60), 0.99, t)


def observation(v, photo_index=0):
    v = np.asarray(v, dtype=np.float32)
    return Observation(photo_index, 0, v)


def unitaire(i):
    v = np.zeros(512, dtype=np.float32)
    v[i] = 1
    return v


@pytest.fixture
def modele():
    m = FauxModele()
    with patch.object(embeddings, "_modele", return_value=m):
        yield m


# ------------------------------------------------------------ extraire

def test_liste_vide(modele):
    assert embeddings.extraire([]) == []
    assert modele.appels == 0


def test_dimension_type_et_norme(modele):
    obs = embeddings.extraire([visage(1), visage(2)])
    assert len(obs) == 2
    for o in obs:
        assert o.embedding.shape == (512,)
        assert o.embedding.dtype == np.float32
        assert np.isfinite(o.embedding).all()
        assert abs(np.linalg.norm(o.embedding) - 1) < 1e-4


def test_ordre_et_index_conserves(modele):
    entree = [visage(5, 3, 0), visage(6, 3, 2), visage(7, 9, 1)]
    obs = embeddings.extraire(entree)
    assert [(o.photo_index, o.visage_index) for o in obs] == [(3, 0), (3, 2), (9, 1)]
    seul = embeddings.extraire([entree[1]])[0]
    assert np.allclose(seul.embedding, obs[1].embedding, atol=1e-6)


def test_reproductible(modele):
    a = embeddings.extraire([visage(4)])[0].embedding
    b = embeddings.extraire([visage(4)])[0].embedding
    assert np.array_equal(a, b)


def test_pas_de_seconde_normalisation_des_pixels(modele):
    """Le tenseur MTCNN est transmis tel quel au modèle."""
    vus = []
    modele.sortie = lambda lot: (vus.append(lot.clone()), torch.ones(len(lot), 512))[1]
    v = visage(3)
    embeddings.extraire([v])
    assert torch.equal(vus[0][0], v.tenseur)


def test_par_lots(modele, monkeypatch):
    monkeypatch.setattr(embeddings, "TAILLE_LOT", 2)
    obs = embeddings.extraire([visage(i, i) for i in range(5)])
    assert [o.photo_index for o in obs] == [0, 1, 2, 3, 4]
    assert modele.appels == 3


@pytest.mark.parametrize("tenseur", [
    torch.zeros(3, 112, 112),
    torch.zeros(160, 160, 3),
    torch.zeros(3, 160, 160, dtype=torch.uint8),
    torch.full((3, 160, 160), float("nan")),
    np.zeros((3, 160, 160), dtype=np.float32),
])
def test_tenseur_invalide(modele, tenseur):
    with pytest.raises(ApiError) as exc:
        embeddings.extraire([visage(tenseur=tenseur)])
    assert (exc.value.status_code, exc.value.code) == (422, "validation_echouee")
    assert modele.appels == 0


@pytest.mark.parametrize("valeur", [0.0, float("nan"), float("inf")])
def test_embedding_invalide_refuse(modele, valeur):
    modele.sortie = lambda lot: torch.full((len(lot), 512), valeur)
    with pytest.raises(ApiError) as exc:
        embeddings.extraire([visage()])
    assert exc.value.code == "validation_echouee"


def test_mauvaise_dimension_refusee(modele):
    modele.sortie = lambda lot: torch.ones(len(lot), 128)
    with pytest.raises(ApiError):
        embeddings.extraire([visage()])


def test_modele_charge_une_seule_fois():
    embeddings._modele.cache_clear()
    try:
        faux = MagicMock()
        with patch("facenet_pytorch.InceptionResnetV1", return_value=faux) as constructeur:
            embeddings._modele()
            embeddings._modele()
        constructeur.assert_called_once_with(pretrained="vggface2", device="cpu")
        faux.eval.assert_called_once_with()
    finally:
        embeddings._modele.cache_clear()


# ------------------------------------------------------------ reference

def test_reference_une_photo():
    v = unitaire(7)
    assert np.array_equal(embeddings.reference([observation(v)]), v)


def test_reference_moyenne_normalisee():
    ref = embeddings.reference([observation(unitaire(0)), observation(unitaire(1))])
    attendu = np.zeros(512)
    attendu[:2] = 1 / np.sqrt(2)
    assert ref.dtype == np.float32 and ref.shape == (512,)
    assert np.allclose(ref, attendu, atol=1e-6)
    assert abs(np.linalg.norm(ref) - 1) < 1e-4


def test_reference_vide():
    with pytest.raises(ApiError) as exc:
        embeddings.reference([])
    assert exc.value.code == "validation_echouee"


@pytest.mark.parametrize("vecteur", [
    np.ones(128, dtype=np.float32),
    np.full(512, np.nan, dtype=np.float32),
    np.ones(512, dtype=np.float32),  # non normalisé
])
def test_reference_observation_invalide(vecteur):
    with pytest.raises(ApiError):
        embeddings.reference([observation(vecteur)])


def test_reference_nulle_refusee():
    """Deux vecteurs opposés : la moyenne est nulle, impossible à normaliser."""
    with pytest.raises(ApiError):
        embeddings.reference([observation(unitaire(0)), observation(-unitaire(0))])


def test_distance():
    assert embeddings.distance(unitaire(0), unitaire(0)) == 0
    assert embeddings.distance(unitaire(0), unitaire(1)) == pytest.approx(np.sqrt(2))


# ------------------------------------------------------------ vrai modèle

@pytest.mark.skipif(os.environ.get("P2_MODELE_REEL") != "1",
                    reason="P2_MODELE_REEL=1 pour charger le vrai FaceNet (téléchargement ≈ 110 Mo)")
def test_vrai_facenet():
    embeddings._modele.cache_clear()
    obs = embeddings.extraire([visage(1), visage(1), visage(2)])
    assert all(o.embedding.shape == (512,) and o.embedding.dtype == np.float32 for o in obs)
    assert all(abs(np.linalg.norm(o.embedding) - 1) < 1e-4 for o in obs)
    assert np.allclose(obs[0].embedding, obs[1].embedding, atol=1e-5)  # reproductible
    assert embeddings._modele() is embeddings._modele()
