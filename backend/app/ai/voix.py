"""Reconnaissance vocale : SpeechBrain ECAPA-TDNN + Silero VAD."""

from __future__ import annotations

import shutil
import subprocess
import threading
import tempfile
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
MARGE_AMBIGUITE = 0.05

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
    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg is None:
        raise OSError("ffmpeg est requis pour traiter les fichiers audio.")
    chemin_audio = None
    try:
        with tempfile.NamedTemporaryFile(suffix=".m4a", delete=False) as fichier:
            chemin_audio = fichier.name
            fichier.write(audio)
        cmd = [ffmpeg, "-v", "error", "-i", chemin_audio, "-t", str(DUREE_MAX_S),
               "-ac", "1", "-ar", str(FREQUENCE_AUDIO), "-f", "f32le", "pipe:1"]
        r = subprocess.run(cmd, capture_output=True, timeout=30)
        if r.returncode != 0 or not r.stdout:
            raise AudioInvalide("Audio illisible ou format non supporté.")
        data = np.frombuffer(r.stdout, dtype=np.float32).copy()
    except subprocess.TimeoutExpired:
        raise AudioInvalide("Décodage audio trop long.")
    finally:
        if chemin_audio is not None:
            Path(chemin_audio).unlink(missing_ok=True)
    if not np.all(np.isfinite(data)):
        raise AudioInvalide("Audio corrompu.")
    return torch.from_numpy(data).unsqueeze(0)


def _garder_parole(wav, minimum_s=DUREE_PAROLE_MIN_S):
    """Retire le silence avec Silero VAD ; refuse si trop peu de parole."""
    from silero_vad import collect_chunks, get_speech_timestamps

    mono = wav.squeeze(0)
    ts = get_speech_timestamps(mono, _get_vad(), sampling_rate=FREQUENCE_AUDIO)
    if not ts:
        raise AudioInvalide("Aucune parole détectée.")
    parole = collect_chunks(ts, mono)
    if parole.shape[0] / FREQUENCE_AUDIO < minimum_s:
        raise AudioInvalide(f"Pas assez de parole ({minimum_s} s minimum).")
    return parole.unsqueeze(0)


def extraire_embedding(audio: bytes, *, minimum_s: float = DUREE_PAROLE_MIN_S) -> np.ndarray:
    """Audio brut -> embedding ECAPA 192D float32, normalisé L2."""
    import numpy as np
    import torch

    wav = _garder_parole(_decoder(audio), minimum_s)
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
    """Associe chaque enregistrement à zéro ou un étudiant.

    Les observations proches de deux références restent à vérifier. Une
    association gloutonne, ordonnée par score, empêche qu'un enregistrement
    compte pour plusieurs étudiants ou plusieurs enregistrements pour un
    étudiant. Aucune proposition n'est marquée absent.
    """
    import numpy as np

    if not 0 <= seuil_verifier < seuil_present <= 1:
        raise ValueError("Seuils vocaux invalides.")

    if not etudiants_ids or not observations:
        return [Proposition(etudiant_id=uid, statut=StatutIA.non_reconnu, score=None)
                for uid in etudiants_ids]

    references_valides: dict[str, np.ndarray] = {}
    for uid in etudiants_ids:
        ref = references.get(uid)
        if ref is None:
            continue
        ref = np.asarray(ref, dtype=np.float32)
        norme = np.linalg.norm(ref)
        if ref.shape != (DIMENSION_EMBEDDING_VOIX,) or not np.isfinite(norme) or norme < 1e-9:
            continue
        references_valides[uid] = ref / norme

    observations_valides = []
    for observation in observations:
        o = np.asarray(observation, dtype=np.float32)
        norme = np.linalg.norm(o)
        if o.shape == (DIMENSION_EMBEDDING_VOIX,) and np.isfinite(norme) and norme >= 1e-9:
            observations_valides.append(o / norme)

    scores = {
        uid: [float(np.dot(o, ref)) for o in observations_valides]
        for uid, ref in references_valides.items()
    }
    score_max = {uid: max(v) for uid, v in scores.items() if v}

    observations_ambigues: set[int] = set()
    etudiants_ambigus: set[str] = set()
    for index in range(len(observations_valides)):
        candidats = sorted(
            ((scores[uid][index], uid) for uid in scores), reverse=True
        )
        if (len(candidats) >= 2
                and candidats[1][0] >= seuil_verifier
                and candidats[0][0] - candidats[1][0] <= MARGE_AMBIGUITE):
            observations_ambigues.add(index)
            etudiants_ambigus.update((candidats[0][1], candidats[1][1]))

    associations: dict[str, float] = {}
    observations_utilisees: set[int] = set(observations_ambigues)
    aretes = sorted(
        ((score, index, uid)
         for uid, valeurs in scores.items()
         for index, score in enumerate(valeurs)
         if score >= seuil_verifier and index not in observations_ambigues),
        reverse=True,
    )
    for score, index, uid in aretes:
        if index in observations_utilisees or uid in associations:
            continue
        observations_utilisees.add(index)
        associations[uid] = score

    propositions = []
    for uid in etudiants_ids:
        score = score_max.get(uid)
        if score is None:
            statut = StatutIA.non_reconnu
        elif uid in etudiants_ambigus:
            statut = StatutIA.a_verifier
        elif uid in associations and associations[uid] >= seuil_present:
            statut = StatutIA.present
        elif score >= seuil_verifier:
            statut = StatutIA.a_verifier
        else:
            statut = StatutIA.non_reconnu
        propositions.append(Proposition(etudiant_id=uid, statut=statut,
                                        score=round(score, 4) if score is not None else None))
    return propositions
