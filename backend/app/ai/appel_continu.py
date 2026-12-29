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
    from rapidfuzz.fuzz import ratio, token_sort_ratio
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
    nom_compact = "".join(mots)
    def score(cible):
        cible = normaliser(cible)
        cible_mots = cible.split()
        if not cible_mots:
            return 0
        # Exige au moins 2 mots quand le nom cible en comporte plusieurs
        # (évite qu'un prénom seul ne déclenche un faux positif), tout en
        # tolérant une coupure d'espace ("Al Hayane" vs "alhayane").
        if len(cible_mots) >= 2 and len(mots) < 2:
            return 0
        if abs(len(cible_mots) - len(mots)) > 1:
            return 0
        cible_compact = "".join(cible_mots)
        return max(token_sort_ratio(nom, cible), ratio(nom_compact, cible_compact))
    a, b = score(attendu), score(suivant)
    if max(a, b) < 74 or abs(a - b) < 8:
        return vide
    return {"nom": "actuel" if a > b else "suivant", "reponse": rep}


@lru_cache(maxsize=1)
def modele():
    from faster_whisper import WhisperModel
    return WhisperModel(os.getenv("APPEL_MODELE", "base"), device="cpu",
                        compute_type="int8", cpu_threads=os.cpu_count() or 4)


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
        prompt = ", ".join(p for p in (attendu.strip(), suivant.strip(), "présent", "présente", "absent", "absente") if p)
        segments, _ = modele().transcribe(audio, language="fr", beam_size=1,
            initial_prompt=prompt, without_timestamps=True,
            condition_on_previous_text=False, vad_filter=False, temperature=0.0)
        texte = " ".join(s.text.strip() for s in segments if s.no_speech_prob < 0.65).strip()
        return {"texte": texte, **analyser(texte, attendu, suivant)}
    except Exception as exc:
        raise ApiError(503, "dictee_indisponible", "Vérifiez le modèle de transcription.") from exc
    finally:
        _lock.release()
