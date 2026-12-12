"""Filières, groupes, modules, affectations (CONTRAT_API.md §4.2).

Le `code` est immuable : il n'existe pas dans les schémas de modification
(un `PATCH` qui l'envoie est refusé en 422).
"""

from pydantic import Field

from .communs import Schema

Code = Field(min_length=1, max_length=30, pattern=r"^[A-Za-z0-9][A-Za-z0-9_-]*$")


class FiliereOut(Schema):
    id: str
    code: str
    libelle: str


class FiliereCreate(Schema):
    code: str = Code
    libelle: str = Field(min_length=1, max_length=100)


class FiliereUpdate(Schema):
    libelle: str | None = Field(default=None, min_length=1, max_length=100)


class GroupeOut(Schema):
    id: str
    code: str
    libelle: str
    filiere_id: str
    filiere: str
    annee_universitaire: str
    effectif: int


class GroupeCreate(Schema):
    code: str = Code
    libelle: str = Field(min_length=1, max_length=100)
    filiere_id: str = Field(min_length=1)
    annee_universitaire: str = Field(pattern=r"^\d{4}/\d{4}$")


class GroupeUpdate(Schema):
    libelle: str | None = Field(default=None, min_length=1, max_length=100)
    filiere_id: str | None = Field(default=None, min_length=1)
    annee_universitaire: str | None = Field(default=None, pattern=r"^\d{4}/\d{4}$")


class ModuleOut(Schema):
    id: str
    code: str
    libelle: str
    filiere_id: str
    filiere: str
    heures: int


class ModuleCreate(Schema):
    code: str = Code
    libelle: str = Field(min_length=1, max_length=100)
    filiere_id: str = Field(min_length=1)
    heures: int = Field(ge=1, le=500)


class ModuleUpdate(Schema):
    libelle: str | None = Field(default=None, min_length=1, max_length=100)
    filiere_id: str | None = Field(default=None, min_length=1)
    heures: int | None = Field(default=None, ge=1, le=500)


class AffectationOut(Schema):
    id: str
    professeur_id: str
    professeur: str
    module_id: str
    module: str
    groupe_id: str
    groupe: str


class AffectationCreate(Schema):
    professeur_id: str = Field(min_length=1)
    module_id: str = Field(min_length=1)
    groupe_id: str = Field(min_length=1)
