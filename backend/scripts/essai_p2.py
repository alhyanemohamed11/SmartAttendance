"""Essai manuel de la personne 2 avec de vraies photos (sans Firebase).

Calcule la référence d'un étudiant à partir de 1 à 5 photos, affiche ses
caractéristiques, puis (optionnel) la distance avec d'autres photos.
Rien n'est enregistré.

Depuis `backend`, environnement IA activé :

    python -m scripts.essai_p2 moi1.jpg moi2.jpg moi3.jpg
    python -m scripts.essai_p2 moi1.jpg moi2.jpg --comparer moi4.jpg ami.jpg

Lecture des distances (FaceNet, vecteurs normalisés, de 0 à 2) :
    < 0,9  même personne très probable
    0,9 à 1,1  zone à vérifier
    > 1,1  personne différente probable
"""

import argparse
import sys
import time
from pathlib import Path

from app.ai import detection, embeddings
from app.ai.enrolement import preparer_reference
from app.errors import ApiError
from app.services.interfaces import Fichier


def fichier(chemin: str) -> Fichier:
    p = Path(chemin)
    mime = "image/png" if p.suffix.lower() == ".png" else "image/jpeg"
    return Fichier(nom=p.name, type_mime=mime, contenu=p.read_bytes())


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("photos", nargs="+", help="1 à 5 photos de l'étudiant (JPEG ou PNG)")
    parser.add_argument("--comparer", nargs="*", default=[], help="photos à comparer à la référence")
    args = parser.parse_args(argv)

    debut = time.perf_counter()
    try:
        ref = preparer_reference([fichier(c) for c in args.photos])
    except ApiError as e:
        print(f"REFUSÉ  {e.status_code} {e.code} : {e.message}")
        return 1
    import numpy as np

    print(f"Référence OK en {time.perf_counter() - debut:.1f} s")
    print(f"  photos      : {len(args.photos)}")
    print(f"  forme       : {ref.shape}  type : {ref.dtype}")
    print(f"  norme L2    : {np.linalg.norm(ref):.6f}")
    print(f"  5 premières : {[round(float(x), 4) for x in ref[:5]]}")

    for i, chemin in enumerate(args.photos):
        (v,) = detection.detecter(fichier(chemin).contenu, i)
        (o,) = embeddings.extraire([v])
        print(f"  {Path(chemin).name:<24} visage {v.bbox} confiance {v.probabilite_detection:.3f}"
              f"  distance à la référence {embeddings.distance(o.embedding, ref):.3f}")

    for chemin in args.comparer:
        try:
            visages = detection.detecter(fichier(chemin).contenu, 0)
        except ApiError as e:
            print(f"  comparer {Path(chemin).name:<15} ignorée : {e.code}")
            continue
        for o in embeddings.extraire(visages):
            print(f"  comparer {Path(chemin).name:<15} distance {embeddings.distance(o.embedding, ref):.3f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
