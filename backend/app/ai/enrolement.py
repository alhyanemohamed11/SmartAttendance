
"""Enrôlement facial des étudiants.

Responsable : Personne 2.
"""

from __future__ import annotations

from typing import TYPE_CHECKING

from ..services.interfaces import Fichier

if TYPE_CHECKING:
    import numpy as np


def preparer_reference(
    photos: list[Fichier],
) -> np.ndarray:
    """Préparer la référence biométrique d'un étudiant.

    Travail à réaliser :
        - Appeler detection.detecter.
        - Vérifier qu'il existe exactement un visage
          par photo.
        - Appeler embeddings.extraire.
        - Appeler embeddings.reference.

    Sortie :
        Embedding facial de référence.

    L'autorisation, le consentement et l'enregistrement
    atomique dans Firestore doivent être assurés
    avec le service d'enrôlement.
    """

    raise NotImplementedError(
        "Enrôlement facial à développer par la personne 2."
    )
