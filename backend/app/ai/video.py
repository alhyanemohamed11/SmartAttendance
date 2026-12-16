"""Extraction des frames avec OpenCV — Personne 1."""
from collections.abc import Iterator
import math
from pathlib import Path
import tempfile
import time

from ..errors import ApiError
from .types import Frame

MAX_DUREE_SECONDES = 15
MAX_TAILLE_VIDEO = 30 * 1024 * 1024
INTERVALLE_SECONDES = 1.0
MAX_FRAMES = 15
MAX_LARGEUR = 1280
MAX_HAUTEUR = 720
MAX_PIXELS = MAX_LARGEUR * MAX_HAUTEUR
MIN_INTERVALLE_SECONDES = 1 / 60
MAX_FPS = 60
MAX_DECODAGE_SECONDES = 30


def _resolution_valide(largeur, hauteur):
    return (0 < max(largeur, hauteur) <= MAX_LARGEUR
            and 0 < min(largeur, hauteur) <= MAX_HAUTEUR)


def _invalide(message):
    return ApiError(422, "video_invalide", message)


def extraire_frames(video: bytes, intervalle_secondes: float = INTERVALLE_SECONDES,
                    max_frames: int = MAX_FRAMES) -> Iterator[Frame]:
    """Décoder séquentiellement un MP4 et produire des images BGR uint8."""
    import cv2
    import numpy as np

    if not isinstance(video, bytes) or not 0 < len(video) <= MAX_TAILLE_VIDEO:
        raise _invalide("Taille vidéo invalide.")
    if len(video) < 16 or video[4:8] != b"ftyp":
        raise _invalide("Conteneur MP4 attendu.")
    if not math.isfinite(intervalle_secondes) or intervalle_secondes < MIN_INTERVALLE_SECONDES:
        raise ValueError("Intervalle positif et fini requis.")
    if not isinstance(max_frames, int) or not 1 <= max_frames <= MAX_FRAMES:
        raise ValueError("Nombre de frames hors limites.")
    with tempfile.TemporaryDirectory(prefix="smartattendance-video-") as dossier:
        chemin = Path(dossier) / "capture.mp4"
        chemin.write_bytes(video)
        cap = cv2.VideoCapture()
        debut = time.monotonic()
        try:
            if not cap.open(str(chemin), cv2.CAP_FFMPEG, [
                cv2.CAP_PROP_OPEN_TIMEOUT_MSEC, 5000,
                cv2.CAP_PROP_READ_TIMEOUT_MSEC, 5000]):
                raise _invalide("Impossible d'ouvrir la vidéo.")
            cap.set(cv2.CAP_PROP_ORIENTATION_AUTO, 1)
            fps = cap.get(cv2.CAP_PROP_FPS)
            nombre = cap.get(cv2.CAP_PROP_FRAME_COUNT)
            largeur = cap.get(cv2.CAP_PROP_FRAME_WIDTH)
            hauteur = cap.get(cv2.CAP_PROP_FRAME_HEIGHT)
            if not all(math.isfinite(x) and x > 0 for x in (fps, nombre, largeur, hauteur)):
                raise _invalide("Métadonnées vidéo invalides.")
            if fps > MAX_FPS or nombre / fps > MAX_DUREE_SECONDES + 1e-6:
                raise _invalide("Durée ou fréquence vidéo excessive.")
            if not _resolution_valide(largeur, hauteur):
                raise _invalide("Résolution vidéo excessive.")
            lus = produits = 0
            prochain = 0.0
            while True:
                if time.monotonic() - debut > MAX_DECODAGE_SECONDES:
                    raise _invalide("Délai de décodage dépassé.")
                ok, image = cap.read()
                if time.monotonic() - debut > MAX_DECODAGE_SECONDES:
                    raise _invalide("Delai de decodage depasse.")
                if not ok:
                    break
                if lus >= math.ceil(MAX_DUREE_SECONDES * fps):
                    raise _invalide("Vidéo trop longue.")
                if (image is None or image.ndim != 3 or image.shape[2] != 3
                        or image.dtype != np.uint8 or image.size == 0
                        or not _resolution_valide(image.shape[1], image.shape[0])):
                    raise _invalide("Image vidéo invalide.")
                timestamp = lus / fps
                lus += 1
                if produits < max_frames and timestamp + 1e-9 >= prochain:
                    pause = time.monotonic()
                    yield Frame(index=produits, timestamp_ms=timestamp * 1000, image=image)
                    debut += time.monotonic() - pause
                    produits += 1
                    prochain += intervalle_secondes
                    while prochain <= timestamp:
                        prochain += intervalle_secondes
            if not lus or lus < int(nombre):
                raise _invalide("Vidéo vide ou décodage incomplet.")
        except cv2.error as exc:
            raise _invalide("Erreur de décodage vidéo.") from exc
        finally:
            cap.release()
