"""Personne 3 — comparaison faciale (`app/ai/reconnaissance.py`).

Embeddings synthétiques : des directions orthonormées de dimension 512.
Un visage à la distance d d'une référence r est construit dans le plan
(r, u) avec u orthogonal à r : v = cos(t)·r + sin(t)·u, où d = 2·sin(t/2).
"""

import math

import numpy as np
import pytest

from app.ai.embeddings import distance
from app.ai.reconnaissance import MARGE_AMBIGUITE, comparer
from app.ai.types import Observation
from app.schemas.communs import StatutIA

DIM = 512


@pytest.fixture(scope="module")
def base():
    """40 vecteurs unitaires deux à deux orthogonaux (float32)."""
    q, _ = np.linalg.qr(np.random.default_rng(0).normal(size=(DIM, 40)))
    return [q[:, k].astype(np.float32) for k in range(40)]


def a_distance(ref, d, u):
    """Vecteur unitaire à la distance euclidienne d de ref (u ⟂ ref)."""
    t = 2 * math.asin(d / 2)
    v = math.cos(t) * ref.astype(np.float64) + math.sin(t) * u.astype(np.float64)
    return (v / np.linalg.norm(v)).astype(np.float32)


def obs(frame, visage, embedding):
    return Observation(photo_index=frame, visage_index=visage, embedding=embedding)


def par_id(propositions):
    return {p.etudiant_id: p for p in propositions}


# ------------------------------------------------------------ Seuils

def test_statuts_selon_distance(base):
    refs = {"e1": base[0], "e2": base[1], "e3": base[2]}
    observations = [
        obs(0, 0, a_distance(base[0], 0.60, base[10])),
        obs(0, 1, a_distance(base[1], 1.00, base[11])),
        obs(0, 2, a_distance(base[2], 1.30, base[12])),
    ]
    r = par_id(comparer(observations, ["e1", "e2", "e3"], refs))
    assert r["e1"].statut == StatutIA.present and r["e1"].score == pytest.approx(0.60, abs=1e-3)
    assert r["e2"].statut == StatutIA.a_verifier and r["e2"].score == pytest.approx(1.00, abs=1e-3)
    assert r["e3"].statut == StatutIA.non_reconnu and r["e3"].score is None


def test_bornes_incluses(base):
    """d == seuil_bas → present ; d == seuil_haut → a_verifier."""
    v1 = a_distance(base[0], 0.70, base[10])
    v2 = a_distance(base[1], 1.00, base[11])
    d1, d2 = distance(v1, base[0]), distance(v2, base[1])
    refs = {"e1": base[0], "e2": base[1]}
    r = par_id(comparer([obs(0, 0, v1), obs(0, 1, v2)], ["e1", "e2"], refs,
                        seuil_bas=d1, seuil_haut=d2))
    assert r["e1"].statut == StatutIA.present
    assert r["e2"].statut == StatutIA.a_verifier


@pytest.mark.parametrize("bas, haut", [(0.4, 1.1), (0.9, 1.6), (1.0, 1.0), (1.2, 1.1)])
def test_seuils_invalides(bas, haut):
    with pytest.raises(ValueError):
        comparer([], ["e1"], {}, seuil_bas=bas, seuil_haut=haut)


# ------------------------------------------------------------ Garanties

def test_une_proposition_par_etudiant_dans_l_ordre(base):
    refs = {"e1": base[0]}
    r = comparer([obs(0, 0, a_distance(base[0], 0.5, base[10]))], ["e3", "e1", "e2", "e1"], refs)
    assert [p.etudiant_id for p in r] == ["e3", "e1", "e2"]


def test_jamais_absent(base):
    refs = {"e1": base[0]}
    r = comparer([obs(0, 0, base[20])], ["e1", "e2"], refs)
    assert all(p.statut in {StatutIA.present, StatutIA.a_verifier, StatutIA.non_reconnu} for p in r)
    assert "absent" not in {p.statut.value for p in r}


def test_non_enrole_reste_non_reconnu(base):
    refs = {"e1": base[0], "e2": base[1]}
    observations = [obs(0, 0, a_distance(base[0], 0.6, base[10])),
                    obs(0, 1, a_distance(base[1], 1.3, base[11]))]
    r = par_id(comparer(observations, ["e1", "e2", "e3"], refs))
    assert r["e1"].statut == StatutIA.present
    assert r["e2"].statut == StatutIA.non_reconnu
    assert r["e3"].statut == StatutIA.non_reconnu and r["e3"].score is None


def test_visage_inconnu_sans_faux_identifiant(base):
    refs = {"e1": base[0]}
    r = comparer([obs(0, 0, base[25])], ["e1"], refs)  # distance √2 ≈ 1,41
    assert [(p.etudiant_id, p.statut) for p in r] == [("e1", StatutIA.non_reconnu)]


def test_reference_hors_groupe_ignoree(base):
    """Un visage proche d'un étudiant extérieur n'est attribué à personne."""
    refs = {"e1": base[0], "x9": base[1]}
    r = comparer([obs(0, 0, a_distance(base[1], 0.3, base[10]))], ["e1"], refs)
    assert [p.etudiant_id for p in r] == ["e1"]
    assert r[0].statut == StatutIA.non_reconnu


def test_aucune_observation(base):
    r = comparer([], ["e1", "e2"], {"e1": base[0]})
    assert all(p.statut == StatutIA.non_reconnu and p.score is None for p in r)


def test_aucune_reference(base):
    r = comparer([obs(0, 0, base[0])], ["e1"], {})
    assert r[0].statut == StatutIA.non_reconnu


# ------------------------------------------------------------ Références et observations invalides

@pytest.mark.parametrize("mauvaise", [
    np.zeros(DIM, np.float32),                       # vecteur nul
    np.full(DIM, np.nan, np.float32),                # NaN
    np.ones(128, np.float32) / math.sqrt(128),       # mauvaise dimension
    np.ones(DIM, np.float32),                        # non normalisé
])
def test_reference_invalide_ignoree(base, mauvaise):
    refs = {"e1": mauvaise, "e2": base[1]}
    observations = [obs(0, 0, base[0]), obs(0, 1, a_distance(base[1], 0.5, base[11]))]
    r = par_id(comparer(observations, ["e1", "e2"], refs))
    assert r["e1"].statut == StatutIA.non_reconnu
    assert r["e2"].statut == StatutIA.present


def test_observation_invalide_ignoree(base):
    refs = {"e1": base[0]}
    observations = [obs(0, 0, np.full(DIM, np.nan, np.float32)),
                    obs(0, 1, a_distance(base[0], 0.5, base[10]))]
    r = comparer(observations, ["e1"], refs)
    assert r[0].statut == StatutIA.present


# ------------------------------------------------------------ Association dans une frame

def test_doublon_dans_une_frame(base):
    """Deux visages proches de e1 dans la même frame : un seul lui est attribué."""
    refs = {"e1": base[0], "e2": base[1]}
    observations = [obs(0, 0, a_distance(base[0], 0.4, base[10])),
                    obs(0, 1, a_distance(base[0], 0.5, base[11]))]
    r = par_id(comparer(observations, ["e1", "e2"], refs))
    assert r["e1"].statut == StatutIA.present
    assert r["e1"].score == pytest.approx(0.4, abs=1e-3)
    assert r["e2"].statut == StatutIA.non_reconnu


def test_association_optimale(base):
    """Le hongrois choisit l'association globale, pas le meilleur visage d'abord.

    Le visage A est à ≈ 0,63 de e1 et ≈ 0,89 de e2 ; le visage B à 0,35 de e1
    et ≈ 1,41 de e2. L'optimum global donne B→e1 et A→e2. Comme A ressemble
    davantage à e1 qu'à e2, e2 reste à vérifier : on ne valide pas une
    identité qu'un autre étudiant explique mieux.
    """
    r1, r2 = base[0], base[1]
    a = (0.80 * r1.astype(np.float64) + 0.60 * r2.astype(np.float64))
    a = (a / np.linalg.norm(a)).astype(np.float32)
    b = a_distance(r1, 0.35, base[10])
    da1, da2, db2 = distance(a, r1), distance(a, r2), distance(b, r2)
    assert da1 < da2 <= 1.10 and db2 > 1.10  # hypothèses du scénario
    r = par_id(comparer([obs(0, 0, a), obs(0, 1, b)], ["e1", "e2"], {"e1": r1, "e2": r2}))
    assert r["e1"].statut == StatutIA.present and r["e1"].score == pytest.approx(0.35, abs=1e-3)
    assert r["e2"].statut == StatutIA.a_verifier and r["e2"].score == pytest.approx(da2, abs=1e-3)


def test_identite_ambigue_a_verifier(base):
    """Un visage presque aussi proche de deux étudiants → a_verifier."""
    r1, r2 = base[0], base[1]
    v = (r1.astype(np.float64) + r2.astype(np.float64)) / 2 + 0.1 * base[10]
    v = (v / np.linalg.norm(v)).astype(np.float32)
    d1, d2 = distance(v, r1), distance(v, r2)
    assert abs(d1 - d2) < MARGE_AMBIGUITE and max(d1, d2) <= 0.90
    r = par_id(comparer([obs(0, 0, v)], ["e1", "e2"], {"e1": r1, "e2": r2}))
    attribue = [p for p in r.values() if p.statut != StatutIA.non_reconnu]
    assert len(attribue) == 1 and attribue[0].statut == StatutIA.a_verifier


# ------------------------------------------------------------ Fusion multi-frames

def test_fusion_garde_le_meilleur_score(base):
    refs = {"e1": base[0]}
    observations = [obs(0, 0, a_distance(base[0], 1.00, base[10])),
                    obs(1, 0, a_distance(base[0], 0.55, base[11])),
                    obs(2, 0, a_distance(base[0], 0.95, base[12]))]
    r = comparer(observations, ["e1"], refs)
    assert len(r) == 1
    assert r[0].statut == StatutIA.present and r[0].score == pytest.approx(0.55, abs=1e-3)


def test_doublons_entre_frames_comptes_une_fois(base):
    refs = {"e1": base[0], "e2": base[1]}
    observations = [obs(f, 0, a_distance(base[0], 0.5, base[10 + f])) for f in range(5)]
    r = comparer(observations, ["e1", "e2"], refs)
    assert [p.etudiant_id for p in r] == ["e1", "e2"]
    assert r[1].statut == StatutIA.non_reconnu


def test_meme_visage_index_dans_frames_differentes(base):
    """visage_index 0 de la frame 0 et de la frame 1 sont deux observations."""
    refs = {"e1": base[0], "e2": base[1]}
    observations = [obs(0, 0, a_distance(base[0], 0.5, base[10])),
                    obs(1, 0, a_distance(base[1], 0.5, base[11]))]
    r = par_id(comparer(observations, ["e1", "e2"], refs))
    assert r["e1"].statut == StatutIA.present and r["e2"].statut == StatutIA.present


def test_ambigu_puis_net_dans_une_autre_frame(base):
    """Une frame nette suffit : le statut present l'emporte sur l'ambiguïté."""
    r1, r2 = base[0], base[1]
    v = (r1.astype(np.float64) + r2.astype(np.float64)) / 2 + 0.1 * base[10]
    v = (v / np.linalg.norm(v)).astype(np.float32)
    net = a_distance(r1, 0.5, base[11])
    r = par_id(comparer([obs(0, 0, v), obs(1, 0, net)], ["e1", "e2"], {"e1": r1, "e2": r2}))
    assert r["e1"].statut == StatutIA.present and r["e1"].score == pytest.approx(0.5, abs=1e-3)
