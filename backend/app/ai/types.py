
"""Structures de données communes aux modules IA."""

from __future__ import annotations

from dataclasses import dataclass
from typing import TYPE_CHECKING

from ..schemas.communs import StatutIA

if TYPE_CHECKING:
    import numpy as np
    import torch


@dataclass(frozen=True)
class Frame:
    """Frame extraite de la vidéo par OpenCV.

    image : tableau NumPy BGR uint8.
    """

    index: int
    timestamp_ms: float
    image: np.ndarray


@dataclass(frozen=True)
class Visage:
    """Visage détecté et préparé par MTCNN.

    tenseur : float32, CPU, CHW (3, 160, 160).
    photo_index : index de la photo ou de la frame.
    bbox : x1, y1, x2, y2.
    """

    photo_index: int
    visage_index: int
    bbox: tuple[int, int, int, int]
    probabilite_detection: float
    tenseur: torch.Tensor


@dataclass(frozen=True)
class Observation:
    """Embedding facial produit par FaceNet.

    embedding : vecteur float32 de 512 dimensions,
    normalisé L2.
    """

    photo_index: int
    visage_index: int
    embedding: np.ndarray


@dataclass(frozen=True)
class Proposition:
    """Proposition de reconnaissance pour un étudiant."""

    etudiant_id: str
    statut: StatutIA
    score: float | None = None
