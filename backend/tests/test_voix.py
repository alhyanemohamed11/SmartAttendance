"""Garanties vocales : association unique, révocation et médias temporaires."""

from types import SimpleNamespace
import subprocess
from pathlib import Path

import numpy as np
import pytest

from app.ai import voix
from app.ai.service_voix import ServiceVoix
from app.repositories.profils import MemoireProfilRepository
from app.schemas.communs import StatutIA
def _vecteur(index: int) -> np.ndarray:
    resultat = np.zeros(192, dtype=np.float32)
    resultat[index] = 1.0
    return resultat


def test_un_enregistrement_ne_valide_qu_un_etudiant():
    resultat = voix.comparer_voix(
        [_vecteur(0)], ["e1", "e2", "e3"],
        {"e1": _vecteur(0), "e2": _vecteur(1), "e3": _vecteur(2)},
    )
    presents = [r for r in resultat if r.statut is StatutIA.present]
    assert [r.etudiant_id for r in presents] == ["e1"]


def test_match_ambigu_est_transmis_a_verifier():
    proche = _vecteur(0).copy()
    proche[1] = 0.02
    proche /= np.linalg.norm(proche)
    resultat = voix.comparer_voix(
        [_vecteur(0)], ["e1", "e2"], {"e1": _vecteur(0), "e2": proche}
    )
    assert all(r.statut is StatutIA.a_verifier for r in resultat)


def test_plusieurs_enregistrements_ne_doublent_pas_un_etudiant():
    resultat = voix.comparer_voix(
        [_vecteur(0), _vecteur(0)], ["e1", "e2"],
        {"e1": _vecteur(0), "e2": _vecteur(1)},
    )
    assert sum(r.statut is StatutIA.present for r in resultat) == 1


def test_decoder_utilise_un_fichier_temporaire_et_le_supprime(monkeypatch, tmp_path):
    chemins = []

    def decoder(cmd, **kwargs):
        chemin = cmd[cmd.index("-i") + 1]
        chemins.append(chemin)
        assert chemin != "pipe:0"
        assert open(chemin, "rb").read() == "audio en mémoire".encode()
        assert "input" not in kwargs
        return SimpleNamespace(returncode=0, stdout=np.zeros(32000, dtype=np.float32).tobytes())

    monkeypatch.setattr(voix.shutil, "which", lambda _: "/usr/bin/ffmpeg")
    monkeypatch.setattr(voix.tempfile, "tempdir", str(tmp_path))
    monkeypatch.setattr(voix.subprocess, "run", decoder)
    resultat = voix._decoder("audio en mémoire".encode())
    assert resultat.shape == (1, 32000)
    assert len(chemins) == 1
    assert not Path(chemins[0]).exists()


def test_decoder_supprime_le_temporaire_apres_timeout(monkeypatch, tmp_path):
    chemins = []

    def decoder(cmd, **kwargs):
        chemin = cmd[cmd.index("-i") + 1]
        chemins.append(chemin)
        assert open(chemin, "rb").read() == b"audio temporaire"
        raise subprocess.TimeoutExpired(cmd, 30)

    monkeypatch.setattr(voix.shutil, "which", lambda _: "/usr/bin/ffmpeg")
    monkeypatch.setattr(voix.tempfile, "tempdir", str(tmp_path))
    monkeypatch.setattr(voix.subprocess, "run", decoder)
    with pytest.raises(voix.AudioInvalide, match="trop long"):
        voix._decoder(b"audio temporaire")
    assert len(chemins) == 1
    assert not Path(chemins[0]).exists()


def test_decoder_m4a_superieur_a_64_ko_avec_index_final(monkeypatch, tmp_path):
    ffmpeg = voix.shutil.which("ffmpeg")
    if ffmpeg is None:
        pytest.skip("ffmpeg non installé")
    source = tmp_path / "index-final.m4a"
    subprocess.run(
        [ffmpeg, "-v", "error", "-f", "lavfi", "-i",
         "anoisesrc=color=pink:sample_rate=48000:amplitude=0.8", "-t", "3",
         "-c:a", "aac", "-b:a", "256k", str(source)],
        check=True, capture_output=True, timeout=30,
    )
    audio = source.read_bytes()
    assert len(audio) > 64 * 1024
    assert audio[4:8] == b"ftyp"
    assert audio.rfind(b"moov") > audio.rfind(b"mdat")

    monkeypatch.setattr(voix.shutil, "which", lambda _: ffmpeg)
    resultat = voix._decoder(audio)
    assert resultat.shape[0] == 1
    assert resultat.shape[1] > 0


def test_ffmpeg_absent_est_signale_sans_ecrire_de_temporaire(monkeypatch):
    monkeypatch.setattr(voix.shutil, "which", lambda _: None)
    with pytest.raises(OSError, match="ffmpeg"):
        voix._decoder(b"audio temporaire")


def test_revoquer_supprime_empreinte_vocale_sans_changer_le_visage(contexte, donnees):
    donnees["empreintes_voix"]["e1"] = {"etudiant_id": "e1", "embedding": [0.0] * 192}
    visage_avant = donnees["etudiants"]["e1"].get("embedding_visage")
    admin = MemoireProfilRepository(donnees).profil("a1")
    ServiceVoix(contexte).revoquer_voix(admin, "e1")
    assert "e1" not in donnees["empreintes_voix"]
    assert donnees["etudiants"]["e1"].get("embedding_visage") == visage_avant


def test_professeur_ne_peut_pas_revoquer_empreinte_vocale(contexte, donnees):
    donnees["empreintes_voix"]["e1"] = {"etudiant_id": "e1", "embedding": [0.0] * 192}
    professeur = MemoireProfilRepository(donnees).profil("p1")
    with pytest.raises(Exception) as erreur:
        ServiceVoix(contexte).revoquer_voix(professeur, "e1")
    assert getattr(erreur.value, "status_code", None) == 403
    assert "e1" in donnees["empreintes_voix"]
