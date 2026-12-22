"""Essai manuel de la personne 3 : appel facial réel sur une vidéo (sans Firebase).

1. Calcule la référence de chaque étudiant à partir de 1 à 5 photos
   (détection P1 + FaceNet P2, comme l'enrôlement).
2. Extrait les frames d'une vidéo MP4 (P1), détecte les visages (P1),
   calcule leurs embeddings (P2).
3. Affiche, pour chaque visage de chaque frame, sa distance à chaque
   référence, puis le résultat de `comparer()` (P3).

Rien n'est enregistré : ni photo, ni vidéo, ni embedding. N'utiliser que des
photos et vidéos de personnes qui ont donné leur accord.

Depuis `backend`, environnement IA activé :

    python -m scripts.essai_p3 salle.mp4 --etudiant rajae moi1.jpg moi2.jpg moi3.jpg
    python -m scripts.essai_p3 salle.mp4 --etudiant rajae moi1.jpg moi2.jpg \\
                                         --etudiant amie amie1.jpg amie2.jpg

Lecture des distances (FaceNet, vecteurs normalisés, de 0 à 2) :
    <= seuil bas (0,90)              present
    entre seuil bas et seuil haut    a_verifier
    > seuil haut (1,10)              non_reconnu
"""

import argparse
import sys
import time
from pathlib import Path

from app.ai import detection, embeddings, video
from app.ai.enrolement import preparer_reference
from app.ai.reconnaissance import SEUIL_BAS, SEUIL_HAUT, comparer
from app.errors import ApiError
from app.services.interfaces import Fichier


def fichier(chemin: str) -> Fichier:
    p = Path(chemin)
    mime = "image/png" if p.suffix.lower() == ".png" else "image/jpeg"
    return Fichier(nom=p.name, type_mime=mime, contenu=p.read_bytes())


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("video", help="vidéo MP4 de la salle (15 s maximum)")
    parser.add_argument("--etudiant", nargs="+", action="append", required=True,
                        metavar=("NOM", "PHOTO"), help="nom puis 1 à 5 photos de l'étudiant")
    parser.add_argument("--seuil-bas", type=float, default=SEUIL_BAS)
    parser.add_argument("--seuil-haut", type=float, default=SEUIL_HAUT)
    args = parser.parse_args(argv)

    # 1. Références (comme l'enrôlement, sans écriture).
    references = {}
    for nom, *photos in args.etudiant:
        if not photos:
            parser.error(f"--etudiant {nom} : au moins une photo est requise")
        debut = time.perf_counter()
        try:
            references[nom] = preparer_reference([fichier(c) for c in photos])
        except ApiError as e:
            print(f"RÉFÉRENCE REFUSÉE  {nom} : {e.status_code} {e.code} — {e.message}")
            return 1
        print(f"Référence {nom:<12} {len(photos)} photo(s) en {time.perf_counter() - debut:.1f} s")

    # 2. Vidéo → frames → visages → embeddings.
    debut = time.perf_counter()
    try:
        visages, nb_frames = [], 0
        for frame in video.extraire_frames(Path(args.video).read_bytes()):
            nb_frames += 1
            trouves = detection.detecter_frame(frame)
            print(f"  frame {frame.index:>2} ({frame.timestamp_ms / 1000:5.1f} s) : {len(trouves)} visage(s)")
            visages.extend(trouves)
        observations = embeddings.extraire(visages)
    except ApiError as e:
        print(f"VIDÉO REFUSÉE  {e.status_code} {e.code} — {e.message}")
        return 1
    print(f"Vidéo : {nb_frames} frame(s), {len(visages)} visage(s) détecté(s), "
          f"{time.perf_counter() - debut:.1f} s")

    # 3. Distances détaillées (pour calibrer les seuils).
    print("\nDistances visage → référence :")
    for o in observations:
        d = {nom: embeddings.distance(o.embedding, ref) for nom, ref in references.items()}
        detail = "  ".join(f"{nom} {v:.3f}" for nom, v in sorted(d.items(), key=lambda p: p[1]))
        print(f"  frame {o.photo_index:>2} visage {o.visage_index} : {detail}")

    # 4. Résultat de la personne 3.
    propositions = comparer(observations, list(references), references,
                            seuil_bas=args.seuil_bas, seuil_haut=args.seuil_haut)
    print(f"\nRésultat comparer() (seuils {args.seuil_bas} / {args.seuil_haut}) :")
    for p in propositions:
        score = "—" if p.score is None else f"{p.score:.3f}"
        print(f"  {p.etudiant_id:<12} {p.statut.value:<12} distance {score}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
