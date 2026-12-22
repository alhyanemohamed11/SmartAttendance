"""Extraction des embeddings faciaux — Personne 2.

Technologies : FaceNet (InceptionResnetV1 pré-entraîné sur VGGFace2) et PyTorch.

Entrée : les `Visage` préparés par la personne 1 (tenseur float32 CPU
3×160×160, déjà standardisé par MTCNN : on ne le normalise pas une 2e fois).
Sortie : une `Observation` par visage, dans le même ordre, avec un vecteur
float32 de 512 dimensions, fini et de norme L2 égale à 1.

Le même modèle et le même prétraitement servent à l'enrôlement et à l'appel.
"""

from __future__ import annotations

from functools import lru_cache
from threading import Lock
from typing import TYPE_CHECKING

from ..errors import ApiError
from .types import Observation, Visage

if TYPE_CHECKING:
    import numpy as np


DIMENSION_EMBEDDING = 512
FORME_TENSEUR = (3, 160, 160)
TOLERANCE_NORME = 1e-4
# En dessous, le vecteur est considéré comme nul (impossible à normaliser).
NORME_MIN = 1e-6
# Nombre de visages passés au modèle en une fois (mémoire bornée).
TAILLE_LOT = 32
MODELE = "facenet-pytorch/InceptionResnetV1/vggface2"

_LOCK = Lock()


def _invalide(message: str) -> ApiError:
    return ApiError(422, "validation_echouee", message)


@lru_cache(maxsize=1)
def _modele():
    """InceptionResnetV1 chargé une seule fois, en mode évaluation, sur CPU.

    Les poids (≈ 110 Mo) sont téléchargés au premier appel puis gardés en
    cache par facenet-pytorch (dossier ~/.cache/torch).
    """
    from facenet_pytorch import InceptionResnetV1

    return InceptionResnetV1(pretrained="vggface2", device="cpu").eval()


def _normaliser(vecteur) -> np.ndarray:
    """Vecteur float32 (512,) de norme 1, ou `ApiError` s'il est invalide."""
    import numpy as np

    v = np.asarray(vecteur, dtype=np.float64)
    if v.shape != (DIMENSION_EMBEDDING,) or not np.isfinite(v).all():
        raise _invalide("Embedding facial invalide.")
    norme = float(np.linalg.norm(v))
    if not np.isfinite(norme) or norme < NORME_MIN:
        raise _invalide("Embedding facial nul.")
    return (v / norme).astype(np.float32)


def _verifier_tenseur(visage: Visage):
    import torch

    t = visage.tenseur
    if (not isinstance(t, torch.Tensor) or tuple(t.shape) != FORME_TENSEUR
            or not t.is_floating_point()):
        raise _invalide("Visage préparé invalide.")
    t = t.detach().to(device="cpu", dtype=torch.float32)
    if not torch.isfinite(t).all():
        raise _invalide("Visage préparé invalide.")
    return t


def extraire(
    visages: list[Visage],
) -> list[Observation]:
    """Générer les embeddings des visages préparés.

    Une liste vide renvoie une liste vide. Les index de photo (ou de frame)
    et de visage sont conservés. Un embedding nul, NaN ou infini est refusé
    (422 `validation_echouee`).
    """
    if not visages:
        return []

    import torch

    tenseurs = [_verifier_tenseur(v) for v in visages]
    sorties = []
    with _LOCK, torch.inference_mode():
        modele = _modele()
        for debut in range(0, len(tenseurs), TAILLE_LOT):
            lot = torch.stack(tenseurs[debut:debut + TAILLE_LOT])
            sortie = modele(lot)
            sorties.extend(sortie.detach().to("cpu", torch.float64).numpy())

    if len(sorties) != len(visages):
        raise _invalide("Nombre d'embeddings inattendu.")
    return [
        Observation(
            photo_index=v.photo_index,
            visage_index=v.visage_index,
            embedding=_normaliser(e),
        )
        for v, e in zip(visages, sorties)
    ]


def verifier_embedding(embedding) -> np.ndarray:
    """Contrôler un embedding déjà calculé : float32 (512,), fini, norme 1."""
    import numpy as np

    v = np.asarray(embedding)
    if (v.shape != (DIMENSION_EMBEDDING,) or not np.isfinite(v).all()
            or abs(float(np.linalg.norm(v.astype(np.float64))) - 1.0) > TOLERANCE_NORME):
        raise _invalide("Embedding facial invalide.")
    return v.astype(np.float32)


def reference(
    observations: list[Observation],
) -> np.ndarray:
    """Embedding de référence d'un étudiant : moyenne normalisée L2.

    Chaque observation doit être un embedding valide (float32, 512, norme 1).
    Sortie : vecteur float32 de 512 dimensions et de norme 1.
    """
    import numpy as np

    if not observations:
        raise _invalide("Aucun embedding pour calculer la référence.")
    vecteurs = np.stack([verifier_embedding(o.embedding).astype(np.float64)
                         for o in observations])
    return _normaliser(vecteurs.mean(axis=0))


def distance(a, b) -> float:
    """Distance euclidienne entre deux embeddings normalisés (0 à 2)."""
    import numpy as np

    return float(np.linalg.norm(np.asarray(a, np.float64) - np.asarray(b, np.float64)))
