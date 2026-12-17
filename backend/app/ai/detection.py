"""Détection et prétraitement facial — Personne 1."""
from functools import lru_cache
from io import BytesIO
from threading import Lock
import math

from ..errors import ApiError
from .types import Frame, Visage

TAILLE_VISAGE = 160
MIN_FACE_SIZE_MTCNN = 20
MIN_TAILLE_ENROLEMENT = 40
MIN_TAILLE_VIDEO = 20
MIN_PROBABILITE = 0.90
MAX_PIXELS = 16_000_000
_LOCK = Lock()

@lru_cache(maxsize=1)
def _modele():
    from facenet_pytorch import MTCNN
    return MTCNN(keep_all=True, image_size=TAILLE_VISAGE,
                 min_face_size=MIN_FACE_SIZE_MTCNN,
                  post_process=True, device="cpu").eval()


def _erreur(code, message):
    return ApiError(422, code, message)


def _analyser(image, index, enrolement):
    import numpy as np
    import torch
    largeur, hauteur = image.size
    taille_min = MIN_TAILLE_ENROLEMENT if enrolement else MIN_TAILLE_VIDEO
    with _LOCK, torch.inference_mode():
        modele = _modele()
        boites, probabilites = modele.detect(image)
        nombre = 0 if boites is None else len(boites)
        if enrolement and nombre == 0:
            raise _erreur("aucun_visage", "La photo doit contenir exactement un visage.")
        resultats = []
        if nombre:
            for i, (boite, proba) in enumerate(zip(boites, probabilites)):
                try:
                    boite = np.asarray(boite, dtype=np.float64)
                    proba = float(proba)
                except (TypeError, ValueError, OverflowError):
                    continue
                if boite.shape != (4,) or not np.isfinite(boite).all() or not math.isfinite(proba):
                    continue
                x1, y1, x2, y2 = boite
                bbox = (max(0, math.floor(x1)), max(0, math.floor(y1)),
                        min(largeur, math.ceil(x2)), min(hauteur, math.ceil(y2)))
                a, b, c, d = bbox
                if not MIN_PROBABILITE <= proba <= 1.0 or min(c-a, d-b) < taille_min:
                    continue
                tenseurs = modele.extract(image, np.array([bbox]), None)
                if tenseurs is None:
                    continue
                tenseur = tenseurs[0].to(device="cpu", dtype=torch.float32).contiguous()
                if tuple(tenseur.shape) != (3, 160, 160) or not torch.isfinite(tenseur).all():
                    continue
                resultats.append(Visage(index, i, bbox, float(proba), tenseur))
    # Enrôlement : on compte les visages APRÈS le filtrage (confiance, taille),
    # pour qu'une fausse détection faible du décor ne fasse pas refuser la photo.
    if enrolement and len(resultats) > 1:
        raise _erreur("plusieurs_visages", "La photo doit contenir exactement un visage.")
    if enrolement and not resultats:
        raise _erreur("validation_echouee", "Qualité du visage insuffisante.")
    return resultats


def detecter(contenu: bytes, photo_index: int) -> list[Visage]:
    from PIL import Image, ImageOps
    try:
        with Image.open(BytesIO(contenu)) as source:
            if source.format not in ("JPEG", "PNG") or source.width * source.height > MAX_PIXELS:
                raise ValueError("Format ou dimensions invalides")
            image = ImageOps.exif_transpose(source).convert("RGB")
    except (OSError, ValueError, Image.DecompressionBombError) as exc:
        raise _erreur("validation_echouee", "Photo invalide.") from exc
    return _analyser(image, photo_index, True)


def detecter_frame(frame: Frame) -> list[Visage]:
    import numpy as np
    from PIL import Image
    image = frame.image
    if (not isinstance(image, np.ndarray) or image.dtype != np.uint8
            or image.ndim != 3 or image.shape[2] != 3 or not image.size
            or image.shape[0] * image.shape[1] > MAX_PIXELS):
        raise _erreur("validation_echouee", "Frame invalide.")
    return _analyser(Image.fromarray(image[:, :, ::-1].copy()), frame.index, False)
