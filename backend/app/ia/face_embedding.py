"""
P2 - Face embeddings and student enrollment.
"""

import torch
import numpy as np
from facenet_pytorch import InceptionResnetV1


def load_face_model():
    raise NotImplementedError


def extract_embedding(face):
    raise NotImplementedError


def enroll_student(student_id, face):
    raise NotImplementedError