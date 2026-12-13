"""
P3 - Face recognition and comparison.
"""

import numpy as np
from scipy.spatial.distance import cdist
from scipy.optimize import linear_sum_assignment


def compare_embeddings(embedding, references):
    raise NotImplementedError


def recognize_faces(embeddings, references):
    raise NotImplementedError


def calibrate_thresholds(test_data):
    raise NotImplementedError


def merge_photo_results(results):
    raise NotImplementedError