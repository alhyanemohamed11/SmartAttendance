"""
P1 - Face detection and preprocessing.
"""

import cv2
import numpy as np
from PIL import Image
from facenet_pytorch import MTCNN


def detect_faces(image):
    raise NotImplementedError


def align_faces(image):
    raise NotImplementedError


def check_face_quality(face):
    raise NotImplementedError