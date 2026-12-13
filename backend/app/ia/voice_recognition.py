"""
P4 - Speaker recognition and AI fusion.
"""

import torch
import torchaudio
import numpy as np

from speechbrain.inference.speaker import EncoderClassifier
from silero_vad import load_silero_vad
from scipy.spatial.distance import cosine


def load_voice_model():
    raise NotImplementedError


def preprocess_audio(audio):
    raise NotImplementedError


def extract_voice_embedding(audio):
    raise NotImplementedError


def enroll_voice(student_id, audio):
    raise NotImplementedError


def verify_voice(embedding, reference):
    raise NotImplementedError


def fuse_results(face_result, voice_result):
    raise NotImplementedError