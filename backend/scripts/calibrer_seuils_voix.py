"""Calibre des seuils cosinus sur des voix de volontaires consentants.

Les audios restent à leur emplacement d'origine. Le script n'enregistre ni
les audios ni les embeddings et n'affiche aucun identifiant de volontaire.
"""

from __future__ import annotations

import argparse
from itertools import combinations
from pathlib import Path

import numpy as np

from app.ai.voix import extraire_embedding

EXTENSIONS = {".wav", ".m4a", ".mp3", ".ogg", ".aac"}


def calibrer(racine: Path) -> tuple[float, float, float, float, int, int]:
    groupes = [d for d in racine.iterdir() if d.is_dir()]
    embeddings: list[list[np.ndarray]] = []
    for groupe in groupes:
        fichiers = sorted(
            f for f in groupe.iterdir()
            if f.is_file() and f.suffix.lower() in EXTENSIONS
        )
        if len(fichiers) < 2:
            continue
        embeddings.append([
            extraire_embedding(f.read_bytes()) for f in fichiers
        ])

    if len(embeddings) < 2:
        raise ValueError("Fournissez au moins deux volontaires avec deux audios chacun.")

    memes: list[float] = []
    differents: list[float] = []
    for groupe in embeddings:
        memes.extend(float(np.dot(a, b)) for a, b in combinations(groupe, 2))
    for i, groupe_a in enumerate(embeddings):
        for groupe_b in embeddings[i + 1:]:
            differents.extend(float(np.dot(a, b)) for a in groupe_a for b in groupe_b)

    seuil_verifier = float(np.quantile(differents, 0.95))
    borne_genuine = float(np.quantile(memes, 0.05))
    if borne_genuine <= seuil_verifier:
        raise ValueError(
            "Les scores se chevauchent : ne déployez pas de seuil automatique. "
            "Collectez davantage d'échantillons consentis et gardez la validation manuelle."
        )
    seuil_present = (seuil_verifier + borne_genuine) / 2
    faux_accept = sum(s >= seuil_present for s in differents) / len(differents)
    faux_rejet = sum(s < seuil_present for s in memes) / len(memes)
    return seuil_present, seuil_verifier, faux_accept, faux_rejet, len(memes), len(differents)


def main() -> int:
    parser = argparse.ArgumentParser(
        description=(
            "Calibre les seuils sur des enregistrements de volontaires "
            "ayant donné leur consentement."
        )
    )
    parser.add_argument(
        "repertoire", type=Path,
        help="Répertoire contenant un sous-répertoire par volontaire pseudonymisé.",
    )
    parser.add_argument(
        "--consentement-confirme", action="store_true",
        help="Confirmez que chaque volontaire a accepté l'usage de ses audios pour calibrer les seuils.",
    )
    args = parser.parse_args()
    if not args.consentement_confirme:
        parser.error("obtenez le consentement de chaque volontaire puis passez --consentement-confirme")
    try:
        present, verifier, fa, fr, n_meme, n_different = calibrer(args.repertoire)
    except (OSError, ValueError, RuntimeError) as erreur:
        print(f"Calibration impossible : {erreur}")
        return 1

    print(f"voix_seuil_present={present:.4f}")
    print(f"voix_seuil_verifier={verifier:.4f}")
    print(f"paires même volontaire={n_meme}, paires volontaires différents={n_different}")
    print(f"taux faux acceptés estimé={fa:.1%}, faux rejets estimé={fr:.1%}")
    print("Ces estimations dépendent des volontaires et des conditions de capture.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
