
"""Extraction des embeddings faciaux.

Technologies : FaceNet et PyTorch.
Responsable : Personne 2.
"""

from __future__ import annotations

from typing import TYPE_CHECKING

from .types import Observation, Visage

if TYPE_CHECKING:
    import numpy as np


DIMENSION_EMBEDDING = 512


def extraire(
    visages: list[Visage],
) -> list[Observation]:
    """Générer les embeddings des visages préparés.

    Travail à réaliser :
        - Charger InceptionResnetV1 pré-entraîné.
        - Réutiliser le modèle entre les requêtes.
        - Activer le mode eval.
        - Effectuer l'inférence sans gradients.
        - Générer les vecteurs de 512 dimensions.
        - Normaliser les vecteurs L2.

    Sortie :
        Une Observation par visage.
    """

    raise NotImplementedError(
        "Extraction des embeddings à développer "
        "par la personne 2."
    )


def reference(
    observations: list[Observation],
) -> np.ndarray:
    """Calculer l'embedding de référence d'un étudiant.

    Travail à réaliser :
        - Vérifier les observations.
        - Calculer la moyenne des embeddings.
        - Normaliser le vecteur obtenu.

    Sortie :
        Vecteur float32 de 512 dimensions.
    """

    raise NotImplementedError(
        "Embedding de référence à développer "
        "par la personne 2."
    )
