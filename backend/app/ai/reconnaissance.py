"""Comparaison des embeddings et reconnaissance faciale.

Responsable : Personne 3.
"""

from __future__ import annotations

from typing import TYPE_CHECKING

from .types import Observation, Proposition

if TYPE_CHECKING:
    import numpy as np

SEUIL_BAS = 0.90
SEUIL_HAUT = 1.10

def comparer(
    observations: list[Observation],
    etudiants_ids: list[str],
    references: dict[str, np.ndarray],
    seuil_bas: float = SEUIL_BAS,
    seuil_haut: float = SEUIL_HAUT,
) -> list[Proposition]:
    """Comparer les embeddings aux références du groupe.

    Travail à réaliser :

    - Calculer les distances euclidiennes.
    - Identifier les meilleures correspondances.
    - Éviter les associations multiples incorrectes.
    - Fusionner les observations multi-frames.
    - Éliminer les doublons.
    - Appliquer les seuils faciaux.

    Les seuils sont transmis par ServiceVisage.
    Les valeurs par défaut servent notamment aux tests.

    Ce module ne doit pas communiquer directement
    avec Firestore.

    Statuts possibles :
        present
        a_verifier
        non_reconnu

    Garanties :
        - Une proposition par étudiant du groupe.
        - Aucun étudiant extérieur au groupe.
        - Aucun statut absent automatique.
        - Les étudiants non enrôlés restent non reconnus.
    """

    raise NotImplementedError(
        "Reconnaissance à développer par la personne 3."
    )