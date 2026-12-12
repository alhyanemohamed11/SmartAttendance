"""Données de démonstration (`DATA_BACKEND=memoire`).

Mêmes personnes que le mode fictif du mobile : `a1` (admin), `p1`
(professeur), `e1` (étudiante), plus `x1` (compte désactivé). Les séances
sont placées autour de la date du jour : les jours passés sont validés
(avec leurs absences), celles d'aujourd'hui et des jours suivants restent à
faire.
"""

import random
from datetime import date, datetime, time, timedelta, timezone
from typing import Any
from zoneinfo import ZoneInfo

NOMS_G1 = [
    ("Yasmine", "El Idrissi"), ("Omar", "Benali"), ("Salma", "Ouazzani"), ("Ayoub", "Tahiri"),
    ("Imane", "Chraibi"), ("Hamza", "Alaoui"), ("Khadija", "Bennani"), ("Anas", "Lahlou"),
    ("Nour", "Amrani"), ("Mehdi", "Berrada"), ("Ghita", "Sefrioui"), ("Youssef", "Ziani"),
    ("Hiba", "Kettani"), ("Ilyas", "Fassi"), ("Sara", "Lamrani"), ("Adam", "Tazi"),
    ("Rania", "Belhaj"), ("Zakaria", "Naciri"), ("Meryem", "Skalli"), ("Achraf", "Bouzid"),
    ("Lina", "Mernissi"), ("Soufiane", "Hajji"), ("Douae", "Rami"), ("Reda", "Filali"),
]
NOMS_G2 = [
    ("Aya", "Benkirane"), ("Karim", "Sbai"), ("Wiam", "Tounsi"), ("Badr", "Hilali"),
    ("Chaimae", "Idrissi"), ("Nabil", "Cherkaoui"),
]

# Emploi du temps hebdomadaire : jour (0 = lundi) → (groupe, module, prof, début, fin, salle)
EMPLOI_DU_TEMPS = {
    0: [("sit2-g1", "sit203", "p1", "08:30", "10:15", "Salle B12"),
        ("sit2-g1", "sit201", "p1", "10:30", "12:15", "Salle B12"),
        ("sit2-g2", "sit202", "p3", "14:30", "16:15", "Amphi 3")],
    1: [("sit2-g1", "sit204", "p2", "08:30", "10:15", "Salle C4"),
        ("sit2-g2", "sit202", "p1", "10:30", "12:15", "Amphi 3")],
    2: [("sit2-g1", "sit201", "p1", "08:30", "10:15", "Salle B12"),
        ("sit2-g1", "sit203", "p1", "14:30", "16:15", "Labo 2")],
    3: [("sit2-g2", "sit202", "p3", "08:30", "10:15", "Amphi 3"),
        ("sit2-g1", "sit204", "p2", "10:30", "12:15", "Salle C4")],
    4: [("sit2-g1", "sit203", "p1", "08:30", "10:15", "Salle B12"),
        ("sit2-g1", "sit201", "p1", "10:30", "12:15", "Salle B12")],
    5: [("sit2-g1", "sit204", "p2", "08:30", "10:15", "Salle C4")],
}


def nom_professeur(utilisateur: dict[str, Any]) -> str:
    """« Pr. K. Benjelloun »."""
    initiale = (utilisateur.get("prenom") or "?")[:1]
    return f"Pr. {initiale}. {utilisateur.get('nom', '')}"


def donnees_demo(maintenant: datetime | None = None,
                 fuseau: str = "Africa/Casablanca") -> dict[str, dict[str, dict[str, Any]]]:
    maintenant = maintenant or datetime.now(timezone.utc)
    tz = ZoneInfo(fuseau)
    cree = datetime(2026, 9, 1, 8, 0, tzinfo=timezone.utc)

    d: dict[str, dict[str, dict[str, Any]]] = {
        "filieres": {
            "sit": {"code": "SIT", "libelle": "Sécurité IT", "cree_le": cree},
            "gi": {"code": "GI", "libelle": "Génie informatique", "cree_le": cree},
        },
        "groupes": {
            "sit2-g1": {"code": "SIT2-G1", "libelle": "SIT2 – G1", "filiere_id": "sit",
                        "annee_universitaire": "2026/2027", "cree_le": cree},
            "sit2-g2": {"code": "SIT2-G2", "libelle": "SIT2 – G2", "filiere_id": "sit",
                        "annee_universitaire": "2026/2027", "cree_le": cree},
        },
        "modules": {
            "sit201": {"code": "SIT201", "libelle": "Cryptographie", "filiere_id": "sit", "heures": 42},
            "sit202": {"code": "SIT202", "libelle": "Sécurité des réseaux", "filiere_id": "sit", "heures": 42},
            "sit203": {"code": "SIT203", "libelle": "Programmation mobile", "filiere_id": "sit", "heures": 48},
            "sit204": {"code": "SIT204", "libelle": "Conduite de projet", "filiere_id": "sit", "heures": 30},
        },
        "utilisateurs": {},
        "etudiants": {},
        "professeurs": {},
        "empreintes_voix": {},
        "affectations": {},
        "seances": {},
        "absences": {},
        "reclamations": {},
        "notifications": {},
        "journaux": {},
    }
    for m in d["modules"].values():
        m["cree_le"] = cree

    def utilisateur(uid, email, prenom, nom, role, avatar, departement=None, actif=True):
        d["utilisateurs"][uid] = {
            "email": email, "prenom": prenom, "nom": nom, "role": role, "actif": actif,
            "departement": departement, "avatar_index": avatar, "cree_le": cree, "maj_le": cree,
        }
        if role == "professeur":
            d["professeurs"][uid] = {"utilisateur_id": uid, "departement": departement, "cree_le": cree}

    utilisateur("a1", "scolarite@fstg.ac.ma", "Nadia", "Berrada", "admin", 2, "Service de scolarité")
    utilisateur("a2", "m.kabbaj@fstg.ac.ma", "Mounir", "Kabbaj", "admin", 4, "Service informatique")
    utilisateur("p1", "k.benjelloun@fstg.ac.ma", "Karim", "Benjelloun", "professeur", 1,
                "Département Informatique")
    utilisateur("p2", "h.ouali@fstg.ac.ma", "Hind", "Ouali", "professeur", 5, "Département Informatique")
    utilisateur("p3", "r.squalli@fstg.ac.ma", "Rachid", "Squalli", "professeur", 3, "Département Réseaux")
    utilisateur("x1", "ancien@fstg.ac.ma", "Compte", "Désactivé", "professeur", 3,
                "Département Informatique", actif=False)

    def etudiant(uid, prenom, nom, groupe, matricule, avatar, enrole, actif=True):
        email = "y.elidrissi@fstg.ac.ma" if uid == "e1" else \
            f"{prenom[0].lower()}.{nom.lower().replace(' ', '')}@fstg.ac.ma"
        utilisateur(uid, email, prenom, nom, "etudiant", avatar, actif=actif)
        d["etudiants"][uid] = {
            "utilisateur_id": uid, "matricule": matricule, "groupe_id": groupe,
            "consentement_biometrique": enrole, "consentement_le": cree if enrole else None,
            "enrole_visage": enrole, "enrole_visage_le": cree if enrole else None,
            "embedding_visage": [0.0] * 512 if enrole else None,  # ne doit jamais sortir
            "cree_le": cree,
        }

    for i, (prenom, nom) in enumerate(NOMS_G1):
        # Les 3 derniers n'ont pas encore d'empreinte faciale ; e23 est désactivé.
        etudiant(f"e{i + 1}", prenom, nom, "sit2-g1", f"SIT24-{i + 1:03d}", i % 8, i < 21,
                 actif=(i != 22))
    for i, (prenom, nom) in enumerate(NOMS_G2):
        n = len(NOMS_G1) + i + 1
        etudiant(f"e{n}", prenom, nom, "sit2-g2", f"SIT24-{n:03d}", n % 8, True)
    for uid in ("e2", "e3"):
        d["empreintes_voix"][uid] = {"etudiant_id": uid, "embedding": [0.0] * 192,
                                     "modele": "speechbrain/spkrec-ecapa-voxceleb",
                                     "nb_echantillons": 3, "cree_le": cree, "maj_le": cree}

    for jour in EMPLOI_DU_TEMPS.values():
        for groupe, module, prof, *_ in jour:
            aff = f"{prof}__{module}__{groupe}"
            d["affectations"][aff] = {"professeur_id": prof, "module_id": module,
                                      "groupe_id": groupe, "cree_le": cree}

    def membres(groupe):
        return sorted(uid for uid, e in d["etudiants"].items()
                      if e["groupe_id"] == groupe and d["utilisateurs"][uid]["actif"])

    aujourdhui = maintenant.astimezone(tz).date()
    lundi = aujourdhui - timedelta(days=aujourdhui.weekday())
    premier = lundi - timedelta(weeks=3)
    jour: date = premier
    absences_e1 = 0
    while jour < lundi + timedelta(weeks=2):
        for groupe, module, prof, h_debut, h_fin, salle in EMPLOI_DU_TEMPS.get(jour.weekday(), []):
            debut = datetime.combine(jour, time.fromisoformat(h_debut), tz).astimezone(timezone.utc)
            fin = datetime.combine(jour, time.fromisoformat(h_fin), tz).astimezone(timezone.utc)
            sid = f"{jour:%Y%m%d}-{module}-{groupe}"
            p = d["utilisateurs"][prof]
            seance = {
                "module_id": module, "groupe_id": groupe, "professeur_id": prof,
                "module_libelle": d["modules"][module]["libelle"],
                "groupe_libelle": d["groupes"][groupe]["libelle"],
                "professeur_nom": nom_professeur(p), "salle": salle,
                "debut": debut, "fin": fin, "effectif": len(membres(groupe)),
                "statut": "planifiee", "mode": None, "presents": None, "brouillon": None,
                "validee_le": None, "validee_par": None, "cree_le": cree, "cree_par": "a1",
            }
            d["seances"][sid] = seance
            if jour >= aujourdhui:
                continue
            # Jours passés : appel validé.
            rng = random.Random(sid)
            mode = "visage" if rng.random() < 0.5 else "manuel"
            absents = [uid for uid in membres(groupe) if rng.random() < 0.08]
            if groupe == "sit2-g1" and absences_e1 < 4 and rng.random() < 0.3 and "e1" not in absents:
                absents.append("e1")
            if "e1" in absents:
                absences_e1 += 1
            seance.update({
                "statut": "validee", "mode": mode, "presents": seance["effectif"] - len(absents),
                "brouillon": {uid: ("absent" if uid in absents else "present") for uid in membres(groupe)},
                "validee_le": fin + timedelta(minutes=5), "validee_par": prof,
            })
            for uid in absents:
                aid = f"{sid}__{uid}"
                d["absences"][aid] = {
                    "seance_id": sid, "etudiant_id": uid, "module_id": module, "groupe_id": groupe,
                    "professeur_id": prof, "module_libelle": seance["module_libelle"],
                    "professeur_nom": seance["professeur_nom"], "salle": salle,
                    "debut": debut, "fin": fin, "mode": mode, "statut": "non_justifiee",
                    "score": round(rng.uniform(1.12, 1.35), 2) if mode == "visage" else None,
                    "valide_par": prof, "cree_le": fin + timedelta(minutes=5),
                    "maj_le": fin + timedelta(minutes=5),
                }
                d["notifications"][f"n-{aid}"] = {
                    "utilisateur_id": uid, "type": "absence", "titre": "Absence enregistrée",
                    "message": f"{seance['module_libelle']} · validée par {seance['professeur_nom']}",
                    "lue": True, "ref": {"absence_id": aid, "seance_id": sid},
                    "cree_le": fin + timedelta(minutes=5),
                }
            d["journaux"][f"j-{sid}"] = {
                "type": "validation", "action": "appel.valide", "acteur_id": prof,
                "acteur_role": "professeur",
                "texte": f"Pr. {p['nom']} a validé l'appel · {seance['module_libelle']}",
                "details": {"seance_id": sid}, "cree_le": fin + timedelta(minutes=5),
            }
        jour += timedelta(days=1)

    # Réclamations de e1 : la plus ancienne acceptée, la suivante en attente.
    absences_e1_ids = sorted((a for a, v in d["absences"].items() if v["etudiant_id"] == "e1"),
                             key=lambda a: d["absences"][a]["debut"])
    for rang, aid in enumerate(absences_e1_ids[:2]):
        a = d["absences"][aid]
        acceptee = rang == 0
        a["statut"] = "justifiee" if acceptee else "en_reclamation"
        d["reclamations"][aid] = {
            "absence_id": aid, "etudiant_id": "e1", "seance_id": a["seance_id"],
            "module_libelle": a["module_libelle"], "date_absence": a["debut"], "mode": a["mode"],
            "score": a["score"],
            "motif": "maladie" if acceptee else "erreur_reconnaissance",
            "description": "Certificat médical fourni." if acceptee else "J'étais au deuxième rang.",
            "justificatif_nom": "certificat.pdf" if acceptee else None,
            "statut": "acceptee" if acceptee else "en_attente",
            "reponse": "Certificat valide, absence justifiée." if acceptee else None,
            "traitee_par": "a1" if acceptee else None,
            "traitee_le": a["fin"] + timedelta(days=1, hours=2) if acceptee else None,
            "cree_le": a["fin"] + timedelta(days=1),
        }
    # Les deux dernières notifications de e1 restent non lues.
    notifs_e1 = sorted((n for n, v in d["notifications"].items() if v["utilisateur_id"] == "e1"),
                       key=lambda n: d["notifications"][n]["cree_le"])
    for n in notifs_e1[-2:]:
        d["notifications"][n]["lue"] = False
    return d
