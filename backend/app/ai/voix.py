"""Reconnaissance vocale : SpeechBrain ECAPA-TDNN + Silero VAD."""

from __future__ import annotations

import os
import subprocess
import tempfile
import threading
from pathlib import Path
from typing import TYPE_CHECKING

from ..schemas.communs import StatutIA
from .types import Proposition

if TYPE_CHECKING:
    import numpy as np

FREQUENCE_AUDIO = 16000
DIMENSION_EMBEDDING_VOIX = 192
DUREE_PAROLE_MIN_S = 1.5
DUREE_MAX_S = 30.0
MODELE_NOM = "speechbrain/spkrec-ecapa-voxceleb"
MODELE_DIR = Path(__file__).resolve().parents[2] / "models" / "spkrec-ecapa-voxceleb"

_verrou = threading.Lock()
_encodeur = None
_vad = None


class AudioInvalide(ValueError):
    """Audio illisible, trop court ou sans parole."""


def _get_encodeur():
    global _encodeur
    with _verrou:
        if _encodeur is None:
            from speechbrain.inference.speaker import EncoderClassifier
            _encodeur = EncoderClassifier.from_hparams(
                source=MODELE_NOM, savedir=str(MODELE_DIR),
                run_opts={"device": "cpu"},
            )
            _encodeur.eval()
        return _encodeur


def _get_vad():
    global _vad
    with _verrou:
        if _vad is None:
            from silero_vad import load_silero_vad
            _vad = load_silero_vad()
        return _vad


def _decoder(audio: bytes):
    """Octets -> tenseur float32 mono 16 kHz (1, n), via ffmpeg (tous formats)."""
    import numpy as np
    import torch

    if not audio:
        raise AudioInvalide("Fichier audio vide.")
    chemin = None
    try:
        with tempfile.NamedTemporaryFile(delete=False, suffix=".bin") as f:
            f.write(audio)
            chemin = f.name
        cmd = ["ffmpeg", "-v", "error", "-i", chemin, "-t", str(DUREE_MAX_S),
               "-ac", "1", "-ar", str(FREQUENCE_AUDIO), "-f", "f32le", "pipe:1"]
        r = subprocess.run(cmd, capture_output=True, timeout=30)
        if r.returncode != 0 or not r.stdout:
            raise AudioInvalide("Audio illisible ou format non supporté.")
        data = np.frombuffer(r.stdout, dtype=np.float32).copy()
    except subprocess.TimeoutExpired:
        raise AudioInvalide("Décodage audio trop long.")
    finally:
        if chemin and os.path.exists(chemin):
            os.remove(chemin)
    if not np.all(np.isfinite(data)):
        raise AudioInvalide("Audio corrompu.")
    return torch.from_numpy(data).unsqueeze(0)


def _garder_parole(wav):
    """Retire le silence avec Silero VAD ; refuse si trop peu de parole."""
    from silero_vad import collect_chunks, get_speech_timestamps

    mono = wav.squeeze(0)
    ts = get_speech_timestamps(mono, _get_vad(), sampling_rate=FREQUENCE_AUDIO)
    if not ts:
        raise AudioInvalide("Aucune parole détectée.")
    parole = collect_chunks(ts, mono)
    if parole.shape[0] / FREQUENCE_AUDIO < DUREE_PAROLE_MIN_S:
        raise AudioInvalide("Pas assez de parole (1,5 s minimum).")
    return parole.unsqueeze(0)


def extraire_embedding(audio: bytes) -> np.ndarray:
    """Audio brut -> embedding ECAPA 192D float32, normalisé L2."""
    import numpy as np
    import torch

    wav = _garder_parole(_decoder(audio))
    with torch.no_grad():
        emb = _get_encodeur().encode_batch(wav).squeeze().cpu().numpy()
    emb = emb.astype(np.float32)
    if emb.shape != (DIMENSION_EMBEDDING_VOIX,) or not np.all(np.isfinite(emb)):
        raise AudioInvalide("Embedding vocal invalide.")
    norme = float(np.linalg.norm(emb))
    if norme < 1e-9:
        raise AudioInvalide("Embedding vocal nul.")
    return (emb / norme).astype(np.float32)


def construire_reference(embeddings: list[np.ndarray]) -> tuple[np.ndarray, float]:
    """Moyenne normalisée des embeddings + cohérence (cosinus moyen entre échantillons)."""
    import numpy as np

    if not embeddings:
        raise AudioInvalide("Aucun échantillon exploitable.")
    m = np.stack(embeddings)
    n = len(m)
    coherence = 1.0
    if n > 1:
        sims = m @ m.T
        coherence = float((sims.sum() - n) / (n * (n - 1)))
        if coherence < 0.4:
            raise AudioInvalide(
                "Les enregistrements ne semblent pas venir de la même voix. Recommencez.")
    ref = m.mean(axis=0)
    ref = ref / np.linalg.norm(ref)
    return ref.astype(np.float32), coherence


def comparer_voix(
    observations: list[np.ndarray],
    etudiants_ids: list[str],
    references: dict[str, np.ndarray],
    seuil_present: float = 0.75,
    seuil_verifier: float = 0.55,
) -> list[Proposition]:
    """Une proposition par étudiant du groupe. Jamais 'absent'.

    Score = meilleure similarité cosinus parmi les observations.
    Étudiant sans référence ou sans observation -> non_reconnu, score None.
    """
    import numpy as np

    if not 0 <= seuil_verifier < seuil_present <= 1:
        raise ValueError("Seuils vocaux invalides.")

    resultats: list[tuple[str, float | None]] = []
    for uid in etudiants_ids:
        ref = references.get(uid)
        if ref is None or not observations:
            resultats.append((uid, None))
            continue
        ref = np.asarray(ref, dtype=np.float32)
        norme = np.linalg.norm(ref)
        if ref.shape != (DIMENSION_EMBEDDING_VOIX,) or not np.isfinite(norme) or norme < 1e-9:
            resultats.append((uid, None))
            continue
        ref = ref / norme
        score = max(float(np.dot(o, ref)) for o in observations)
        resultats.append((uid, round(score, 4)))

    # Ambiguïté : si plus d'étudiants dépassent le seuil "présent" qu'il n'y a
    # d'observations, on ne tranche pas automatiquement.
    deja_present = [s for _, s in resultats if s is not None and s >= seuil_present]
    ambigu = len(deja_present) > len(observations)

    propositions = []
    for uid, score in resultats:
        if score is None:
            statut = StatutIA.non_reconnu
        elif score >= seuil_present:
            statut = StatutIA.a_verifier if ambigu else StatutIA.present
        elif score >= seuil_verifier:
            statut = StatutIA.a_verifier
        else:
            statut = StatutIA.non_reconnu
        propositions.append(Proposition(etudiant_id=uid, statut=statut, score=score))
    return propositions
