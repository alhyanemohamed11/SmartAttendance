import cv2
import numpy as np
import pytest
from app.ai.video import extraire_frames
from app.errors import ApiError


def creer_video(tmp_path, secondes=3):
    chemin = tmp_path / "test.mp4"
    writer = cv2.VideoWriter(str(chemin), cv2.VideoWriter_fourcc(*"mp4v"), 10, (64, 48))
    assert writer.isOpened(), "Encodeur MP4 indisponible"
    try:
        for i in range(secondes * 10):
            writer.write(np.full((48, 64, 3), i % 255, dtype=np.uint8))
    finally:
        writer.release()
    return chemin.read_bytes()


def test_extraction(tmp_path):
    frames = list(extraire_frames(creer_video(tmp_path)))
    assert [f.index for f in frames] == [0, 1, 2]
    assert [f.timestamp_ms for f in frames] == [0, 1000, 2000]
    assert all(f.image.shape == (48, 64, 3) and f.image.dtype == np.uint8 for f in frames)


def test_limite(tmp_path):
    assert len(list(extraire_frames(creer_video(tmp_path), max_frames=1))) == 1


@pytest.mark.parametrize("video", [b"", b"invalide", b"\x00\x00\x00\x10ftypisom0000"])
def test_invalide(video):
    with pytest.raises(ApiError) as err:
        list(extraire_frames(video))
    assert err.value.status_code == 422
    assert err.value.code == "video_invalide"


def test_trop_longue(tmp_path):
    with pytest.raises(ApiError):
        list(extraire_frames(creer_video(tmp_path, 16)))


@pytest.mark.parametrize("largeur,hauteur,attendu", [(1280,720,True),(720,1280,True),(1600,400,False),(1920,1080,False),(800,800,False)])
def test_resolution_profil_a(largeur, hauteur, attendu):
    from app.ai.video import _resolution_valide
    assert _resolution_valide(largeur, hauteur) == attendu


@pytest.mark.parametrize("intervalle", [0, 1e-100, float("nan")])
def test_intervalle_invalide(tmp_path, intervalle):
    with pytest.raises(ValueError):
        list(extraire_frames(creer_video(tmp_path), intervalle_secondes=intervalle))


def test_pause_consommateur(tmp_path, monkeypatch):
    from app.ai import video
    horloge = [0.0]
    monkeypatch.setattr(video.time, "monotonic", lambda: horloge[0])
    frames = extraire_frames(creer_video(tmp_path))
    try:
        assert next(frames).index == 0
        horloge[0] += 60
        assert [f.index for f in frames] == [1, 2]
    finally:
        frames.close()
