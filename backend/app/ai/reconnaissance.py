"""Comparaison des embeddings et reconnaissance faciale.

Responsable : Personne 3.

Entrée : les observations temporaires de la séance (une par visage détecté,
`photo_index` = index de la frame), la liste des étudiants actifs du groupe,
leurs références faciales valides et consenties, et les seuils.
Sortie : exactement une `Proposition` par étudiant du groupe.

Règles (CONTRAT_IA.md §9) :
- distance euclidienne entre embeddings normalisés (0 à 2) ;
- d <= seuil_bas : present ; seuil_bas < d <= seuil_haut : a_verifier ;
  sinon non_reconnu ;
- dans une frame, association bipartite (algorithme hongrois) : un visage
  correspond au plus à un étudiant, un étudiant au plus à un visage, et une
  correspondance au-delà de seuil_haut n'est jamais forcée ;
- fusion des frames par UID en gardant le meilleur score admissible ;
- une identité ambiguë devient au mieux a_verifier ;
- jamais d'étudiant extérieur au groupe, jamais de faux identifiant,
  jamais de statut absent.

Ce module ne communique pas avec Firestore : les seuils et les références
sont transmis par ServiceVisage.
"""

from __future__ import annotations

from collections import defaultdict
from typing import TYPE_CHECKING

from ..errors import ApiError
from ..schemas.communs import StatutIA
from .embeddings import verifier_embedding
from .types import Observation, Proposition

if TYPE_CHECKING:
    import numpy as np

SEUIL_BAS = 0.90
SEUIL_HAUT = 1.10
SEUIL_MIN = 0.5
SEUIL_MAX = 1.5

# Un visage attribué à un étudiant à la distance d est ambigu si une autre
# référence admissible est à moins de d + MARGE_AMBIGUITE : deux étudiants
# très proches, ou un autre étudiant plus proche (déjà pris par un autre
# visage de la frame). Un visage ambigu ne produit qu'un statut a_verifier.
# Valeur à calibrer.
MARGE_AMBIGUITE = 0.10

# Coût affecté aux paires interdites (d > seuil_haut) dans l'algorithme
# hongrois : supérieur à toute distance possible (0 à 2).
_COUT_INTERDIT = 1e6


def verifier_seuils(seuil_bas: float, seuil_haut: float) -> None:
    """Signaler une configuration invalide (0,5 <= bas < haut <= 1,5)."""
    if not (SEUIL_MIN <= seuil_bas < seuil_haut <= SEUIL_MAX):
        raise ValueError(
            f"Seuils faciaux invalides : il faut {SEUIL_MIN} <= seuil_bas "
            f"< seuil_haut <= {SEUIL_MAX} (reçu {seuil_bas}, {seuil_haut})."
        )


def _valide(embedding) -> np.ndarray | None:
    """Embedding float32 (512,) de norme 1, ou None s'il est invalide."""
    try:
        return verifier_embedding(embedding)
    except ApiError:
        return None


def _associer_frame(
    vecteurs: np.ndarray,
    refs: np.ndarray,
    seuil_haut: float,
) -> list[tuple[int, int, float, bool]]:
    """Association bipartite des visages d'une frame aux références.

    Retourne des tuples (visage, référence, distance, ambigu) ; seules les
    paires admissibles (distance <= seuil_haut) sont conservées.
    """
    import numpy as np
    from scipy.optimize import linear_sum_assignment

    # distances[i, j] : visage i ↔ référence j (calcul en float64).
    distances = np.linalg.norm(
        vecteurs[:, None, :].astype(np.float64) - refs[None, :, :].astype(np.float64),
        axis=2,
    )
    couts = np.where(distances <= seuil_haut, distances, _COUT_INTERDIT)
    lignes, colonnes = linear_sum_assignment(couts)

    paires = []
    for i, j in zip(lignes, colonnes):
        d = float(distances[i, j])
        if d > seuil_haut:
            continue  # ne pas forcer une correspondance
        autres = np.delete(distances[i], j)
        ambigu = bool(np.any((autres <= seuil_haut) & (autres - d < MARGE_AMBIGUITE)))
        paires.append((int(i), int(j), d, ambigu))
    return paires


def comparer(
    observations: list[Observation],
    etudiants_ids: list[str],
    references: dict[str, np.ndarray],
    seuil_bas: float = SEUIL_BAS,
    seuil_haut: float = SEUIL_HAUT,
) -> list[Proposition]:
    """Comparer les embeddings aux références du groupe.

    Garanties :
        - Une proposition par étudiant du groupe, dans l'ordre reçu.
        - Aucun étudiant extérieur au groupe.
        - Aucun statut absent automatique.
        - Les étudiants non enrôlés (ou à la référence invalide) restent
          non reconnus.
    """
    import numpy as np

    verifier_seuils(seuil_bas, seuil_haut)

    # Étudiants du groupe, sans doublon, dans l'ordre reçu.
    ids = list(dict.fromkeys(etudiants_ids))

    # Références valides des seuls étudiants du groupe.
    uids_refs: list[str] = []
    vecteurs_refs = []
    for uid in ids:
        if uid in references:
            v = _valide(references[uid])
            if v is not None:
                uids_refs.append(uid)
                vecteurs_refs.append(v)

    # Meilleure distance par UID : sans ambiguïté, et toutes confondues.
    meilleure_nette: dict[str, float] = {}
    meilleure: dict[str, float] = {}

    if uids_refs:
        refs = np.stack(vecteurs_refs)

        # Observations valides regroupées par frame, sans doublon de visage.
        par_frame: dict[int, dict[int, np.ndarray]] = defaultdict(dict)
        for o in observations:
            v = _valide(o.embedding)
            if v is not None:
                par_frame[o.photo_index].setdefault(o.visage_index, v)

        for frame in sorted(par_frame):
            visages = par_frame[frame]
            vecteurs = np.stack(list(visages.values()))
            for _, j, d, ambigu in _associer_frame(vecteurs, refs, seuil_haut):
                uid = uids_refs[j]
                if d < meilleure.get(uid, float("inf")):
                    meilleure[uid] = d
                if not ambigu and d < meilleure_nette.get(uid, float("inf")):
                    meilleure_nette[uid] = d

    propositions = []
    for uid in ids:
        nette = meilleure_nette.get(uid)
        if nette is not None and nette <= seuil_bas:
            propositions.append(Proposition(uid, StatutIA.present, round(nette, 4)))
        elif uid in meilleure:
            # Admissible (<= seuil_haut) mais au-delà de seuil_bas ou ambiguë.
            propositions.append(Proposition(uid, StatutIA.a_verifier, round(meilleure[uid], 4)))
        else:
            propositions.append(Proposition(uid, StatutIA.non_reconnu, None))
    return propositions
