
"""Extraction des frames avec OpenCV.

Responsable : Personne 1.
"""

from collections.abc import Iterator

from .types import Frame


MAX_DUREE_SECONDES = 15
MAX_TAILLE_VIDEO = 30 * 1024 * 1024
INTERVALLE_SECONDES = 1.0
MAX_FRAMES = 15


def extraire_frames(
    video: bytes,
    intervalle_secondes: float = INTERVALLE_SECONDES,
    max_frames: int = MAX_FRAMES,
) -> Iterator[Frame]:
    """Extraire les frames d'une vidéo MP4.

    Entrée :
        Contenu binaire de la vidéo.

    Travail à réaliser :
        - Vérifier la validité de la vidéo.
        - Vérifier la durée maximale.
        - Créer un fichier temporaire si nécessaire.
        - Lire la vidéo avec OpenCV VideoCapture.
        - Extraire une frame par seconde.
        - Limiter le nombre de frames.
        - Supprimer les fichiers temporaires.
        - Libérer VideoCapture.

    Sortie :
        Itérateur de Frame.

    Les images sont au format BGR uint8.

    Une vidéo invalide doit produire une erreur
    ApiError(422, "video_invalide", message).
    """

    raise NotImplementedError(
        "Extraction vidéo à développer par la personne 1."
    )
