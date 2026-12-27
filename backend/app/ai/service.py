"""Point d'entrée commun des services IA.

Ce module délègue les traitements :
- ServiceVisage : Personne 3.
- ServiceVoix : Personne 4.
- Mode combiné : intégration collective.
"""

from ..errors import ApiError
from ..repositories.profils import Profil
from ..schemas.ia import (EnrolementOut, ReconnaissanceOut,
                          ReconnaissanceSegmentOut)
from ..services.interfaces import Fichier

from .service_visage import ServiceVisage
from .service_voix import ServiceVoix

class ServiceIA:
    """Implémentation commune du contrat IAService."""

    def __init__(
        self,
        service_visage: ServiceVisage | None = None,
        service_voix: ServiceVoix | None = None,
    ):
        self.service_visage = (
            service_visage
            if service_visage is not None
            else ServiceVisage()
        )

        self.service_voix = (
            service_voix
            if service_voix is not None
            else ServiceVoix()
        )

    def enroler_visage(
        self,
        demandeur: Profil,
        etudiant_id: str,
        photos: list[Fichier],
    ) -> EnrolementOut:

        return self.service_visage.enroler_visage(
            demandeur,
            etudiant_id,
            photos,
        )

    def reconnaitre(
        self,
        demandeur: Profil,
        seance_id: str,
        video: Fichier,
    ) -> ReconnaissanceOut:

        return self.service_visage.reconnaitre(
            demandeur,
            seance_id,
            video,
        )

    def enroler_voix(
        self,
        demandeur: Profil,
        etudiant_id: str,
        audios: list[Fichier],
    ) -> EnrolementOut:

        return self.service_voix.enroler_voix(
            demandeur,
            etudiant_id,
            audios,
        )

    def revoquer_voix(self, demandeur: Profil, etudiant_id: str) -> None:
        return self.service_voix.revoquer_voix(demandeur, etudiant_id)

    def reconnaitre_voix(
        self,
        demandeur: Profil,
        seance_id: str,
        audios: list[Fichier],
    ) -> ReconnaissanceOut:

        return self.service_voix.reconnaitre_voix(
            demandeur,
            seance_id,
            audios,
        )

    def reconnaitre_segment_voix(
        self, demandeur: Profil, seance_id: str, etudiant_attendu_id: str,
        etudiants_reconnus: list[str], audio: Fichier,
    ) -> ReconnaissanceSegmentOut:
        return self.service_voix.reconnaitre_segment_voix(
            demandeur, seance_id, etudiant_attendu_id, etudiants_reconnus, audio,
        )

    def reconnaitre_combinee(
        self,
        demandeur: Profil,
        seance_id: str,
        video: Fichier,
        audios: list[Fichier],
    ) -> ReconnaissanceOut:
        """À intégrer après validation des deux services."""

        raise ApiError(
            503,
            "service_ia_indisponible",
            "Le mode combiné n'est pas encore disponible.",
        )
