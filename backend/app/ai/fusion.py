"""Fusion des résultats faciaux et vocaux.

Responsabilité collective : personnes 3 et 4.

Ce module sera développé après stabilisation
des deux pipelines indépendants.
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

    - Associer les résultats par identifiant étudiant.
    - Convertir les métriques vers une échelle commune.
    - Calibrer les scores.
    - Appliquer les poids.
    - Gérer les contradictions.
    - Gérer les modalités manquantes.
    - Générer une proposition par étudiant.

    Ne jamais moyenner directement une distance
    euclidienne et une similarité cosinus.

    Ne jamais déclarer automatiquement une absence.
    """

    raise NotImplementedError(
        "Fusion à développer après validation "
        "des pipelines facial et vocal."
    )