"""Transcription de courtes phrases. Aucune identification biométrique."""
import io
import os
import re
import threading
import unicodedata
import wave
from functools import lru_cache

_lock = threading.Lock()
OUI = {"present", "presente", "presence"}
NON = {"absent", "absente", "absence"}


def normaliser(s):
    s = unicodedata.normalize("NFKD", s.casefold())
    s = "".join(c for c in s if not unicodedata.combining(c))
    return " ".join(re.findall(r"[^\W_]+", s, re.UNICODE))


def analyser(texte, attendu, suivant=""):
    """Un segment contient au plus un nom complet puis une réponse."""
    from rapidfuzz.fuzz import token_sort_ratio
    vide = {"nom": "", "reponse": ""}
    if "?" in texte or not attendu.strip():
        return vide
    mots = normaliser(texte).split()
    if not mots or any(m in {"pas", "non", "ne", "jamais"} for m in mots):
        return vide
    rep = ""
    if mots[-1] in OUI | NON:
        rep = "present" if mots.pop() in OUI else "absent"
    if any(m in OUI | NON for m in mots):
        return vide
    if not mots:
        return {"nom": "", "reponse": rep}
    nom = " ".join(mots)
    def score(cible):
        cible = normaliser(cible)
        if not cible or len(cible.split()) != len(mots):
            return 0
        return token_sort_ratio(nom, cible)
    a, b = score(attendu), score(suivant)
    if max(a, b) < 87 or abs(a - b) < 8:
        return vide
    return {"nom": "actuel" if a > b else "suivant", "reponse": rep}


@lru_cache(maxsize=1)
def modele():
    from faster_whisper import WhisperModel
    return WhisperModel(os.getenv("APPEL_MODELE", "small"), device="cpu",
                        compute_type="int8", cpu_threads=4)


def pcm(wav):
    import numpy as np
    with wave.open(io.BytesIO(wav), "rb") as f:
        n = f.getnframes()
        if (f.getnchannels(), f.getsampwidth(), f.getframerate()) != (1, 2, 16000) or not 1 <= n <= 480000:
            raise ValueError("Format WAV incorrect")
        raw = f.readframes(n)
        if len(raw) != 2 * n:
            raise ValueError("Segment incomplet")
    return np.frombuffer(raw, dtype="<i2").astype("float32") / 32768.0


def traiter(wav, attendu, suivant):
    from ..errors import ApiError
    try:
        audio = pcm(wav)
    except (wave.Error, EOFError, ValueError) as exc:
        raise ApiError(422, "audio_invalide", "WAV PCM mono 16 kHz requis.") from exc
    if not _lock.acquire(timeout=5):
        raise ApiError(503, "dictee_occupee", "Transcription occupée.")
    try:
        segments, _ = modele().transcribe(audio, language="fr", beam_size=3,
            condition_on_previous_text=False, vad_filter=False, temperature=0.0)
        texte = " ".join(s.text.strip() for s in segments if s.no_speech_prob < 0.65).strip()
        return {"texte": texte, **analyser(texte, attendu, suivant)}
    except Exception as exc:
        raise ApiError(503, "dictee_indisponible", "Vérifiez le modèle de transcription.") from exc
    finally:
        _lock.release()
