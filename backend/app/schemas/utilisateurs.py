"""Schémas des utilisateurs (CONTRAT_API.md §4.1)."""

from pydantic import BaseModel, ConfigDict

from .communs import Role


class UtilisateurOut(BaseModel):
    """Profil renvoyé par `POST /api/session` et `GET /api/me`.

    Schéma explicite : aucun champ Firestore non prévu (embeddings…) ne peut
    être renvoyé.
    """

    model_config = ConfigDict(extra="forbid")

    id: str
    email: str
    prenom: str
    nom: str
    role: Role
    actif: bool
    detail: str
    departement: str | None = None
    avatar_index: int = 0
    groupe_id: str | None = None
    matricule: str | None = None
    enrole_visage: bool | None = None
    enrole_voix: bool | None = None
