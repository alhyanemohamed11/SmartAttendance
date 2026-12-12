"""Lecture du profil d'un utilisateur : `utilisateurs/{uid}` complété, pour
un étudiant, par `etudiants/{uid}`, son groupe et `empreintes_voix/{uid}`.
"""

from dataclasses import dataclass
from typing import Any, Protocol

from ..schemas.communs import Role
from ..schemas.utilisateurs import UtilisateurOut


@dataclass(frozen=True)
class Profil:
    """Utilisateur authentifié, tel que les routes le reçoivent."""

    id: str
    email: str
    prenom: str
    nom: str
    role: Role
    actif: bool
    departement: str | None = None
    avatar_index: int = 0
    groupe_id: str | None = None
    groupe: str | None = None
    matricule: str | None = None
    enrole_visage: bool | None = None
    enrole_voix: bool | None = None

    @property
    def detail(self) -> str:
        """« groupe · matricule » pour un étudiant, département sinon."""
        if self.role is Role.etudiant:
            return " · ".join(p for p in (self.groupe, self.matricule) if p)
        return self.departement or ""

    def to_out(self) -> UtilisateurOut:
        etudiant = self.role is Role.etudiant
        return UtilisateurOut(
            id=self.id,
            email=self.email,
            prenom=self.prenom,
            nom=self.nom,
            role=self.role,
            actif=self.actif,
            detail=self.detail,
            departement=self.departement,
            avatar_index=self.avatar_index,
            groupe_id=self.groupe_id if etudiant else None,
            matricule=self.matricule if etudiant else None,
            enrole_visage=bool(self.enrole_visage) if etudiant else None,
            enrole_voix=bool(self.enrole_voix) if etudiant else None,
        )


class ProfilInvalide(Exception):
    """Document `utilisateurs` présent mais inexploitable (rôle inconnu…)."""


class ProfilRepository(Protocol):
    def profil(self, uid: str) -> Profil | None:
        """Profil complet, ou `None` si `utilisateurs/{uid}` n'existe pas."""
        ...


def construire_profil(
    uid: str,
    utilisateur: dict[str, Any],
    etudiant: dict[str, Any] | None = None,
    groupe: dict[str, Any] | None = None,
    a_empreinte_voix: bool = False,
) -> Profil:
    try:
        role = Role(utilisateur.get("role"))
    except ValueError as e:
        # Jamais de rôle par défaut : un profil mal formé est refusé.
        raise ProfilInvalide(f"Rôle inconnu pour {uid}") from e
    etu = etudiant or {}
    est_etudiant = role is Role.etudiant
    return Profil(
        id=uid,
        email=str(utilisateur.get("email", "")),
        prenom=str(utilisateur.get("prenom", "")),
        nom=str(utilisateur.get("nom", "")),
        role=role,
        actif=bool(utilisateur.get("actif", False)),
        departement=utilisateur.get("departement"),
        avatar_index=int(utilisateur.get("avatar_index", 0) or 0),
        groupe_id=etu.get("groupe_id") if est_etudiant else None,
        groupe=(groupe or {}).get("libelle") if est_etudiant else None,
        matricule=etu.get("matricule") if est_etudiant else None,
        enrole_visage=bool(etu.get("enrole_visage", False)) if est_etudiant else None,
        enrole_voix=a_empreinte_voix if est_etudiant else None,
    )


class MemoireProfilRepository:
    """Données de démonstration en mémoire (`DATA_BACKEND=memoire`).

    Mêmes comptes que le mode fictif du mobile : `a1` (admin), `p1`
    (professeur), `e1` (étudiante), plus `x1` (compte désactivé).
    """

    def __init__(self, donnees: dict[str, dict[str, dict[str, Any]]] | None = None):
        self._d = donnees if donnees is not None else donnees_demo()

    def profil(self, uid: str) -> Profil | None:
        u = self._d.get("utilisateurs", {}).get(uid)
        if u is None:
            return None
        etu = self._d.get("etudiants", {}).get(uid)
        groupe = None
        if etu and etu.get("groupe_id"):
            groupe = self._d.get("groupes", {}).get(etu["groupe_id"])
        voix = uid in self._d.get("empreintes_voix", {})
        return construire_profil(uid, u, etu, groupe, voix)


class FirestoreProfilRepository:
    """Lecture via le Firebase Admin SDK (`DATA_BACKEND=firestore`)."""

    def __init__(self, client: Any) -> None:
        self._db = client

    def profil(self, uid: str) -> Profil | None:
        snap = self._db.collection("utilisateurs").document(uid).get()
        if not snap.exists:
            return None
        utilisateur = snap.to_dict() or {}
        etudiant = groupe = None
        voix = False
        if utilisateur.get("role") == Role.etudiant.value:
            etu_snap = self._db.collection("etudiants").document(uid).get()
            etudiant = etu_snap.to_dict() if etu_snap.exists else None
            if etudiant and etudiant.get("groupe_id"):
                g = self._db.collection("groupes").document(etudiant["groupe_id"]).get()
                groupe = g.to_dict() if g.exists else None
            # Seul `exists` est lu : l'embedding n'est jamais chargé ici.
            voix = (
                self._db.collection("empreintes_voix").document(uid).get(field_paths=[]).exists
            )
        return construire_profil(uid, utilisateur, etudiant, groupe, voix)


def donnees_demo() -> dict[str, dict[str, dict[str, Any]]]:
    return {
        "utilisateurs": {
            "a1": {
                "email": "scolarite@fstg.ac.ma",
                "prenom": "Nadia",
                "nom": "Berrada",
                "role": "admin",
                "actif": True,
                "departement": "Service de scolarité",
                "avatar_index": 2,
            },
            "p1": {
                "email": "k.benjelloun@fstg.ac.ma",
                "prenom": "Karim",
                "nom": "Benjelloun",
                "role": "professeur",
                "actif": True,
                "departement": "Département Informatique",
                "avatar_index": 1,
            },
            "e1": {
                "email": "y.elidrissi@fstg.ac.ma",
                "prenom": "Yasmine",
                "nom": "El Idrissi",
                "role": "etudiant",
                "actif": True,
                "avatar_index": 0,
            },
            "x1": {
                "email": "ancien@fstg.ac.ma",
                "prenom": "Compte",
                "nom": "Désactivé",
                "role": "professeur",
                "actif": False,
                "departement": "Département Informatique",
                "avatar_index": 3,
            },
        },
        "etudiants": {
            "e1": {
                "utilisateur_id": "e1",
                "matricule": "SIT24-001",
                "groupe_id": "sit2-g1",
                "enrole_visage": True,
                "embedding_visage": [0.0] * 512,  # ne doit jamais sortir
            },
        },
        "groupes": {
            "sit2-g1": {"code": "SIT2-G1", "libelle": "SIT2 – G1", "filiere_id": "sit"},
        },
        "empreintes_voix": {},
    }
