
"""Fusion des résultats faciaux et vocaux.

Responsable : Personne 4.
"""

from .types import Proposition


def fusionner(
    resultats_visage: list[Proposition],
    resultats_voix: list[Proposition],
    poids_visage: float = 0.6,
    poids_voix: float = 0.4,
) -> list[Proposition]:
    """Combiner les résultats des deux modalités.

    Travail à réaliser :
        - Normaliser les métriques.
        - Convertir les distances faciales en scores
          comparables aux scores vocaux.
        - Appliquer les poids.
        - Gérer les modalités manquantes.
        - Générer une proposition par étudiant.

    Ne jamais déclarer automatiquement une absence.
    """

    raise NotImplementedError(
        "Fusion à développer par la personne 4."
    )
