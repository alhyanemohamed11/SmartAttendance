"""Utilisateurs et étudiants (CONTRAT_API.md §4.1)."""

from pydantic import Field, model_validator

from .communs import Role, Schema


class UtilisateurOut(Schema):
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


class UtilisateurCree(UtilisateurOut):
    """Réponse 201 : `mot_de_passe_temporaire` n'apparaît que s'il a été
    généré (affiché une seule fois, jamais stocké)."""

    mot_de_passe_temporaire: str | None = None


class UtilisateurCreate(Schema):
    email: str = Field(pattern=r"^[^@\s]+@[^@\s]+\.[^@\s]+$", max_length=254)
    prenom: str = Field(min_length=1, max_length=100)
    nom: str = Field(min_length=1, max_length=100)
    role: Role
    mot_de_passe_initial: str | None = Field(default=None, min_length=8, max_length=128)
    departement: str | None = Field(default=None, max_length=100)
    matricule: str | None = Field(default=None, min_length=1, max_length=30)
    groupe_id: str | None = Field(default=None, min_length=1)
    actif: bool = True

    @model_validator(mode="after")
    def _champs_selon_role(self) -> "UtilisateurCreate":
        if self.role is Role.etudiant:
            if not self.matricule or not self.groupe_id:
                raise ValueError("matricule et groupe_id sont requis pour un étudiant")
        elif not self.departement:
            raise ValueError("departement est requis pour un professeur ou un admin")
        return self


class UtilisateurUpdate(Schema):
    """L'email n'est pas modifiable (champ refusé)."""

    prenom: str | None = Field(default=None, min_length=1, max_length=100)
    nom: str | None = Field(default=None, min_length=1, max_length=100)
    actif: bool | None = None
    departement: str | None = Field(default=None, max_length=100)
    groupe_id: str | None = Field(default=None, min_length=1)
    matricule: str | None = Field(default=None, min_length=1, max_length=30)


class EtudiantOut(Schema):
    id: str
    prenom: str
    nom: str
    matricule: str
    groupe_id: str
    groupe: str
    avatar_index: int = 0
    enrole_visage: bool
    enrole_voix: bool
