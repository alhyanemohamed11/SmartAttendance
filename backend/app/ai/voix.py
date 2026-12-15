
"""Reconnaissance vocale.

Technologies : SpeechBrain, ECAPA-TDNN et VAD.
Responsable : Personne 4.
"""

from __future__ import annotations

from typing import TYPE_CHECKING

from .types import Proposition

if TYPE_CHECKING:
    import numpy as np


FREQUENCE_AUDIO = 16000
DIMENSION_EMBEDDING_VOIX = 192


def extraire_embedding(
    audio: bytes,
) -> np.ndarray:
    """Prétraiter l'audio et générer un embedding vocal."""

    raise NotImplementedError(
        "Extraction vocale à développer par la personne 4."
    )


def comparer_voix(
    observations: list[np.ndarray],
    etudiants_ids: list[str],
    references: dict[str, np.ndarray],
    seuil_present: float = 0.75,
    seuil_verifier: float = 0.55,
) -> list[Proposition]:
    """Comparer les embeddings avec la similarité cosinus."""

    raise NotImplementedError(
        "Reconnaissance vocale à développer "
        "par la personne 4."
    )
