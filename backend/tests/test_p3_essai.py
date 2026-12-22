"""Personne 3 — le script `scripts/essai_p3.py` s'exécute de bout en bout.

Les modules lourds (OpenCV, MTCNN, FaceNet) sont remplacés par des fonctions
simples ; le vrai essai se fait à la main avec de vraies photos et vidéos.
"""

import numpy as np

from app.ai.types import Frame, Observation
from scripts import essai_p3


def test_essai_p3(monkeypatch, tmp_path, capsys):
    rng = np.random.default_rng(3)
    ref = rng.normal(size=512)
    ref = (ref / np.linalg.norm(ref)).astype(np.float32)

    (tmp_path / "moi.jpg").write_bytes(b"photo")
    (tmp_path / "salle.mp4").write_bytes(b"video")

    monkeypatch.setattr(essai_p3, "preparer_reference", lambda photos: ref)
    monkeypatch.setattr(essai_p3.video, "extraire_frames",
                        lambda contenu: iter([Frame(0, 0.0, None), Frame(1, 1000.0, None)]))
    monkeypatch.setattr(essai_p3.detection, "detecter_frame", lambda frame: [frame.index])
    monkeypatch.setattr(essai_p3.embeddings, "extraire",
                        lambda visages: [Observation(i, 0, ref) for i in visages])

    code = essai_p3.main([str(tmp_path / "salle.mp4"), "--etudiant", "rajae", str(tmp_path / "moi.jpg")])
    sortie = capsys.readouterr().out
    assert code == 0
    assert "2 frame(s), 2 visage(s)" in sortie
    assert "rajae        present" in sortie
