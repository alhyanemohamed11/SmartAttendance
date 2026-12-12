"""Données écrites par scripts/seed.py (sans Firebase)."""

from datetime import datetime, timezone

from scripts.seed import COLLECTIONS, preparer


def test_aucune_donnee_biometrique():
    d = preparer(datetime(2026, 12, 9, 10, tzinfo=timezone.utc), "Africa/Casablanca")
    assert all(e["embedding_visage"] is None for e in d["etudiants"].values())
    assert d["empreintes_voix"] == {}


def test_collections_du_contrat():
    d = preparer(datetime(2026, 12, 9, 10, tzinfo=timezone.utc), "Africa/Casablanca")
    assert set(d) <= set(COLLECTIONS)
    assert {"a1", "p1", "e1", "x1"} <= set(d["utilisateurs"])
