
"""Orchestration et intégration des modules IA.

Responsable : Personne 4.
"""

from ..errors import ApiError
from ..repositories.profils import Profil
from ..schemas.ia import EnrolementOut, ReconnaissanceOut
from ..services.interfaces import Fichier


class ServiceIA:
    """Implémentation cible du contrat IAService."""

    @staticmethod
    def _indisponible():
        raise ApiError(
            503,
            "service_ia_indisponible",
            "Le moteur IA n'est pas encore disponible. "
            "Utilisez l'appel manuel.",
        )

    def enroler_visage(
        self,
        demandeur: Profil,
        etudiant_id: str,
        photos: list[Fichier],
    ) -> EnrolementOut:
        """Intégrer le module d'enrôlement facial."""

        self._indisponible()

    def reconnaitre(
        self,
        demandeur: Profil,
        seance_id: str,
        video: Fichier,
    ) -> ReconnaissanceOut:
        """Orchestrer le pipeline facial.

        1. Vérifier les droits sur la séance.
        2. Charger les étudiants et leurs références.
        3. Extraire les frames.
        4. Détecter les visages.
        5. Générer les embeddings.
        6. Comparer les observations.
        7. Retourner ReconnaissanceOut.
        """

        self._indisponible()

    def enroler_voix(
        self,
        demandeur: Profil,
        etudiant_id: str,
        audios: list[Fichier],
    ) -> EnrolementOut:

        self._indisponible()

    def reconnaitre_voix(
        self,
        demandeur: Profil,
        seance_id: str,
        audios: list[Fichier],
    ) -> ReconnaissanceOut:

        self._indisponible()

    def reconnaitre_combinee(
        self,
        demandeur: Profil,
        seance_id: str,
        video: Fichier,
        audios: list[Fichier],
    ) -> ReconnaissanceOut:

        self._indisponible()
