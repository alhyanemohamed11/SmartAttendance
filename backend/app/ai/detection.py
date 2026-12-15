
"""Détection et prétraitement des visages.

Technologies : OpenCV et MTCNN.
Responsable : Personne 1.
"""

from .types import Frame, Visage


TAILLE_VISAGE = 160


def detecter(
    contenu: bytes,
    photo_index: int,
) -> list[Visage]:
    """Détecter les visages dans une photo.

    Entrée :
        Photo JPEG ou PNG sous forme de bytes.

    Travail à réaliser :
        - Décoder l'image.
        - Convertir BGR vers RGB si nécessaire.
        - Détecter les visages avec MTCNN.
        - Recadrer et aligner les visages.
        - Vérifier leur qualité.
        - Préparer les tenseurs FaceNet.

    Sortie :
        Liste de Visage.

    Chaque tenseur doit être float32, CPU,
    de dimensions (3, 160, 160).

    La standardisation ne doit être appliquée
    qu'une seule fois.
    """

    raise NotImplementedError(
        "Détection photo à développer par la personne 1."
    )


def detecter_frame(
    frame: Frame,
) -> list[Visage]:
    """Détecter tous les visages dans une frame.

    Entrée :
        Frame extraite par video.py.

    Sortie :
        Liste des visages préparés.

    Le champ photo_index de chaque Visage
    correspond à frame.index.

    Une frame sans visage retourne une liste vide.
    """

    raise NotImplementedError(
        "Détection vidéo à développer par la personne 1."
    )
