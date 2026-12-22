from io import BytesIO
from unittest.mock import patch
import numpy as np
import pytest
import torch
from PIL import Image
from app.ai import detection
from app.ai.types import Frame
from app.errors import ApiError

class Modele:
    def __init__(self, boxes):
        self.boxes = boxes
    def detect(self, image):
        return (np.array(self.boxes), np.full(len(self.boxes), .99)) if self.boxes else (None, None)
    def extract(self, image, boxes, path):
        return torch.zeros((1, 3, 160, 160), dtype=torch.float32)

def photo():
    buf = BytesIO()
    Image.new("RGB", (120, 120)).save(buf, format="PNG")
    return buf.getvalue()

@pytest.mark.parametrize("boxes,code", [([], "aucun_visage"), ([[0,0,60,60],[60,60,120,120]], "plusieurs_visages"), ([[0,0,10,10]], "validation_echouee")])
def test_enrolement_erreurs(boxes, code):
    with patch.object(detection, "_modele", return_value=Modele(boxes)):
        with pytest.raises(ApiError) as exc:
            detection.detecter(photo(), 0)
        assert exc.value.code == code
        assert exc.value.status_code == 422

def test_photo():
    with patch.object(detection, "_modele", return_value=Modele([[0,0,60,60]])):
        v, = detection.detecter(photo(), 4)
        assert v.photo_index == 4 and v.bbox == (0,0,60,60)
        assert v.tenseur.shape == (3,160,160)
        assert v.tenseur.dtype == torch.float32 and v.tenseur.device.type == "cpu"

def test_frame():
    frame = Frame(3, 1000., np.zeros((120,120,3), dtype=np.uint8))
    with patch.object(detection, "_modele", return_value=Modele([[0,0,60,60],[60,60,120,120]])):
        assert [v.photo_index for v in detection.detecter_frame(frame)] == [3,3]
    with patch.object(detection, "_modele", return_value=Modele([])):
        assert detection.detecter_frame(frame) == []

def test_photo_invalide():
    with pytest.raises(ApiError):
        detection.detecter(b"invalid", 0)


@pytest.mark.parametrize("box,proba,expected", [
    ([0, 0, 60, 60], .99, 1),
    ([0, 0, float("nan"), 60], .99, 0),
    ([0, 0, 60, 60], None, 0),
    ([0, 0, "invalid", 60], .99, 0),
])
def test_mtcnn_object_dtype(box, proba, expected):
    modele = Modele([box])
    frame = Frame(0, 0., np.zeros((120, 120, 3), dtype=np.uint8))
    with patch.object(modele, "detect", return_value=(np.array([box], dtype=object), np.array([proba], dtype=object))):
        with patch.object(detection, "_modele", return_value=modele):
            assert len(detection.detecter_frame(frame)) == expected


@pytest.mark.parametrize("taille,attendu", [(19, 0), (20, 1), (30, 1), (40, 1)])
def test_seuil_video(taille, attendu):
    frame = Frame(0, 0., np.zeros((120, 120, 3), dtype=np.uint8))
    with patch.object(detection, "_modele", return_value=Modele([[0, 0, taille, taille]])):
        assert len(detection.detecter_frame(frame)) == attendu


@pytest.mark.parametrize("taille", [20, 30, 39])
def test_seuil_enrolement_conserve(taille):
    with patch.object(detection, "_modele", return_value=Modele([[0, 0, taille, taille]])):
        with pytest.raises(ApiError) as exc:
            detection.detecter(photo(), 0)
        assert exc.value.code == "validation_echouee"


def test_seuil_enrolement_limite():
    with patch.object(detection, "_modele", return_value=Modele([[0, 0, 40, 40]])):
        assert len(detection.detecter(photo(), 0)) == 1


def test_configuration_mtcnn_profil_a():
    from unittest.mock import MagicMock
    detection._modele.cache_clear()
    try:
        with patch("facenet_pytorch.MTCNN", return_value=MagicMock()) as constructeur:
            detection._modele()
            constructeur.assert_called_once_with(keep_all=True, image_size=160, min_face_size=20, post_process=True, device="cpu")
    finally:
        detection._modele.cache_clear()


@pytest.mark.parametrize("proba,attendu", [(0.89,0),(0.90,1),(1.0,1),(1.01,0)])
def test_probabilite_profil_a(proba, attendu):
    modele = Modele([[0,0,60,60]])
    frame = Frame(0, 0., np.zeros((120,120,3), dtype=np.uint8))
    with patch.object(modele, "detect", return_value=(np.array([[0,0,60,60]]), np.array([proba]))):
        with patch.object(detection, "_modele", return_value=modele):
            assert len(detection.detecter_frame(frame)) == attendu


def test_enrolement_ignore_fausses_detections_faibles():
    """Photo réelle : le vrai visage à 1,0 et deux fausses détections à 0,8."""
    modele = Modele([[0, 0, 60, 60], [70, 70, 110, 110], [100, 0, 118, 18]])
    with patch.object(modele, "detect", return_value=(
            np.array([[0, 0, 60, 60], [70, 70, 110, 110], [100, 0, 118, 18]]),
            np.array([1.0, 0.85, 0.80]))):
        with patch.object(detection, "_modele", return_value=modele):
            v, = detection.detecter(photo(), 0)
    assert v.bbox == (0, 0, 60, 60) and v.visage_index == 0


def test_enrolement_deux_vrais_visages_refuse():
    modele = Modele([[0, 0, 60, 60], [60, 60, 120, 120]])
    with patch.object(detection, "_modele", return_value=modele):
        with pytest.raises(ApiError) as exc:
            detection.detecter(photo(), 0)
    assert exc.value.code == "plusieurs_visages"
