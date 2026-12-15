"""Intégration du pipeline de reconnaissance faciale.

Responsable : Personne 3.
"""

from ..errors import ApiError
from ..repositories.profils import Profil
from ..schemas.ia import EnrolementOut, ReconnaissanceOut
from ..services.interfaces import Fichier

class ServiceVisage:

    @staticmethod
    def _indisponible():
        raise ApiError(
            503,
            "service_ia_indisponible",
            "Le service facial n'est pas encore disponible.",
        )

    def enroler_visage(
        self,
        demandeur: Profil,
        etudiant_id: str,
        photos: list[Fichier],
    ) -> EnrolementOut:
        """Intégrer le module développé par la personne 2.

        Étapes :
        1. Vérifier les autorisations.
        2. Vérifier le consentement.
        3. Préparer l'embedding de référence.
        4. Enregistrer la référence dans Firestore.
        5. Actualiser le statut d'enrôlement.

        La logique d'enrôlement est développée
        en collaboration avec la personne 2.
        """

        self._indisponible()

    def reconnaitre(
        self,
        demandeur: Profil,
        seance_id: str,
        video: Fichier,
    ) -> ReconnaissanceOut:
        """Orchestrer le pipeline facial.

        Étapes :
        1. Vérifier les autorisations du professeur.
        2. Vérifier la séance.
        3. Charger les étudiants du groupe.
        4. Charger leurs embeddings de référence.
        5. Récupérer les seuils faciaux enregistrés.
        6. Extraire les frames avec video.py.
        7. Détecter les visages avec detection.py.
        8. Extraire les embeddings avec embeddings.py.
        9. Comparer avec reconnaissance.py.
        10. Retourner les propositions au professeur.

        Aucune absence ne doit être enregistrée
        automatiquement.
        """

        self._indisponible()