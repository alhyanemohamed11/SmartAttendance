"""Intégration du pipeline de reconnaissance vocale.

Responsable : Personne 4.
"""

from ..errors import ApiError
from ..repositories.profils import Profil
from ..schemas.ia import EnrolementOut, ReconnaissanceOut
from ..services.interfaces import Fichier

class ServiceVoix:

    @staticmethod
    def _indisponible():
        raise ApiError(
            503,
            "service_ia_indisponible",
            "Le service vocal n'est pas encore disponible.",
        )

    def enroler_voix(
        self,
        demandeur: Profil,
        etudiant_id: str,
        audios: list[Fichier],
    ) -> EnrolementOut:
        """Effectuer l'enrôlement vocal.

        Étapes :
        1. Vérifier les autorisations.
        2. Vérifier le consentement.
        3. Prétraiter les fichiers audio.
        4. Détecter les segments de parole.
        5. Extraire les embeddings vocaux.
        6. Construire la référence vocale.
        7. Enregistrer la référence dans Firestore.
        8. Actualiser le statut d'enrôlement.
        """

        self._indisponible()

    def reconnaitre_voix(
        self,
        demandeur: Profil,
        seance_id: str,
        audios: list[Fichier],
    ) -> ReconnaissanceOut:
        """Orchestrer le pipeline vocal.

        Étapes :
        1. Vérifier les autorisations.
        2. Vérifier la séance.
        3. Charger les étudiants du groupe.
        4. Charger les références vocales.
        5. Récupérer les seuils vocaux.
        6. Prétraiter les fichiers audio.
        7. Extraire les embeddings vocaux.
        8. Calculer les similarités cosinus.
        9. Retourner les propositions.

        Aucune dépendance au pipeline facial.
        Aucune absence automatique.
        """

        self._indisponible()