"""Réclamations (CONTRAT_API.md §4.7)."""

from pydantic import Field

from .communs import AppelMode, DateUTC, Decision, Motif, ReclamationStatut, Schema


class ReclamationCreate(Schema):
    absence_id: str = Field(min_length=1)
    motif: Motif
    description: str = Field(min_length=1, max_length=1000)
    justificatif_nom: str | None = Field(default=None, max_length=200)


class EtudiantReclamation(Schema):
    id: str
    prenom: str
    nom: str
    matricule: str
    groupe: str
    avatar_index: int = 0


class ReclamationOut(Schema):
    id: str
    absence_id: str
    etudiant: EtudiantReclamation
    module: str
    date_absence: DateUTC
    motif: Motif
    description: str
    cree_le: DateUTC
    statut: ReclamationStatut
    reponse: str | None = None
    justificatif: str | None = None
    mode: AppelMode | None = None
    distance: float | None = None


class TraiterRequest(Schema):
    decision: Decision
    reponse: str | None = Field(default=None, max_length=500)
