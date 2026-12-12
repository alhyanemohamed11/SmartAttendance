"""Initialise Firebase avec les données de démonstration.

Depuis `backend/` (environnement virtuel activé, `.env` configuré pour
Firebase ou pour les émulateurs, voir docs/SETUP_FIREBASE.md) :

    python -m scripts.seed --mot-de-passe 'MotDePasseDemo1'
    python -m scripts.seed --mot-de-passe '…' --reinitialiser   # efface puis recrée

Effets :
- crée les comptes Firebase Authentication de démonstration, avec les mêmes
  UID que le mode local (`a1`, `p1`, `e1`…), le *custom claim* `role` et le
  même mot de passe pour tous (jamais affiché ni stocké) ;
- écrit les collections de CONTRAT_FIRESTORE.md (référentiel, séances autour
  de la date du jour, absences, réclamations, notifications, journal).

Aucune donnée biométrique n'est écrite : les étudiants marqués enrôlés n'ont
pas d'embedding (à ré-enrôler avec les modules IA).
"""

import argparse
import getpass
import os
import sys
from datetime import datetime, timezone
from typing import Any

from app.repositories.demo import donnees_demo

COLLECTIONS = (
    "filieres", "groupes", "modules", "utilisateurs", "etudiants", "professeurs", "empreintes_voix",
    "affectations", "seances", "absences", "reclamations", "notifications", "journaux", "parametres",
)
TAILLE_LOT = 400  # un batch Firestore accepte 500 écritures


class SeedErreur(Exception):
    pass


def preparer(maintenant: datetime, fuseau: str) -> dict[str, dict[str, dict[str, Any]]]:
    """Données de démo, sans aucun embedding."""
    d = donnees_demo(maintenant, fuseau)
    for e in d["etudiants"].values():
        e["embedding_visage"] = None
    d["empreintes_voix"] = {}
    return d


def _par_lots(db, operations):
    for i in range(0, len(operations), TAILLE_LOT):
        batch = db.batch()
        for op in operations[i:i + TAILLE_LOT]:
            op(batch)
        batch.commit()


def vider(db) -> int:
    supprimes = 0
    for col in COLLECTIONS:
        refs = [snap.reference for snap in db.collection(col).select([]).stream()]
        _par_lots(db, [lambda b, r=r: b.delete(r) for r in refs])
        supprimes += len(refs)
    return supprimes


def base_vide(db) -> bool:
    return not any(True for col in COLLECTIONS for _ in db.collection(col).limit(1).stream())


def creer_comptes(auth, app, utilisateurs: dict[str, dict], mot_de_passe: str, reinitialiser: bool) -> tuple[int, int]:
    crees = existants = 0
    for uid, u in utilisateurs.items():
        try:
            auth.get_user(uid, app=app)
            if not reinitialiser:
                existants += 1
                auth.set_custom_user_claims(uid, {"role": u["role"]}, app=app)
                continue
            auth.delete_user(uid, app=app)
        except auth.UserNotFoundError:
            pass
        try:
            auth.create_user(uid=uid, email=u["email"], password=mot_de_passe,
                             display_name=f"{u['prenom']} {u['nom']}", disabled=not u["actif"], app=app)
        except auth.EmailAlreadyExistsError as e:
            raise SeedErreur(f"L'email {u['email']} est déjà utilisé par un autre compte Firebase "
                             f"(UID différent de {uid}). Supprimez ce compte dans la console.") from e
        auth.set_custom_user_claims(uid, {"role": u["role"]}, app=app)
        crees += 1
    return crees, existants


def semer(db, auth, app, *, mot_de_passe: str, reinitialiser: bool = False,
          maintenant: datetime | None = None, fuseau: str = "Africa/Casablanca") -> dict[str, int]:
    if len(mot_de_passe) < 8:
        raise SeedErreur("Le mot de passe doit contenir au moins 8 caractères.")
    donnees = preparer(maintenant or datetime.now(timezone.utc), fuseau)
    resultat: dict[str, int] = {}
    if reinitialiser:
        resultat["documents_supprimes"] = vider(db)
    elif not base_vide(db):
        raise SeedErreur("La base contient déjà des données. Relancez avec --reinitialiser pour "
                         "tout effacer et recréer la démonstration.")
    resultat["comptes_crees"], resultat["comptes_existants"] = creer_comptes(
        auth, app, donnees["utilisateurs"], mot_de_passe, reinitialiser)
    operations = [
        (lambda b, c=col, i=id, doc=doc: b.set(db.collection(c).document(i), doc))
        for col, docs in donnees.items() for id, doc in docs.items()
    ]
    _par_lots(db, operations)
    resultat["documents_ecrits"] = len(operations)
    return resultat


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--mot-de-passe", help="mot de passe commun des comptes de démo "
                        "(sinon variable SEED_MOT_DE_PASSE, sinon demandé)")
    parser.add_argument("--reinitialiser", action="store_true",
                        help="EFFACE les collections et les comptes de démo avant de les recréer")
    parser.add_argument("--oui", action="store_true", help="ne pas demander de confirmation")
    args = parser.parse_args(argv)

    from firebase_admin import auth, firestore

    from app.config import get_settings
    from app.firebase import init_firebase

    settings = get_settings()
    if settings.app_env.value == "production":
        print("Refusé : APP_ENV=production. Ce script n'écrit que des données de démonstration.")
        return 2
    mot_de_passe = args.mot_de_passe or os.environ.get("SEED_MOT_DE_PASSE") or \
        getpass.getpass("Mot de passe des comptes de démo : ")

    app = init_firebase(settings)
    cible = ("émulateurs " + settings.google_cloud_project) if settings.utilise_emulateurs \
        else f"projet {app.project_id}"
    if args.reinitialiser and not args.oui:
        reponse = input(f"Effacer toutes les données SmartAttendance du {cible} ? Tapez « oui » : ")
        if reponse.strip().lower() != "oui":
            print("Annulé.")
            return 1
    try:
        r = semer(firestore.client(app), auth, app, mot_de_passe=mot_de_passe,
                  reinitialiser=args.reinitialiser, fuseau=settings.app_timezone)
    except SeedErreur as e:
        print(f"Erreur : {e}")
        return 1
    print(f"Données de démonstration écrites ({cible}) : " + ", ".join(f"{k}={v}" for k, v in r.items()))
    print("Connexion : scolarite@fstg.ac.ma (admin), k.benjelloun@fstg.ac.ma (professeur), "
          "y.elidrissi@fstg.ac.ma (étudiante), avec le mot de passe choisi.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
