"""Absences et accueil étudiant (CONTRAT_API.md §4.6)."""

from typing import Any

from pydantic import Field, model_serializer

from .communs import AbsenceStatut, AppelMode, DateUTC, JourEtat, Schema
from .seances import SeanceOut


class EtudiantResume(Schema):
    id: str
    prenom: str
    nom: str
    matricule: str


class AbsenceOut(Schema):
    id: str
    seance_id: str
    module: str
    professeur: str
    salle: str
    debut: DateUTC
    fin: DateUTC
    mode: AppelMode | None = None
    statut: AbsenceStatut
    score: float | None = None
    reclamation_id: str | None = None
    # Renvoyé uniquement aux rôles A et P : absent (pas `null`) pour un étudiant.
    etudiant: EtudiantResume | None = None

    @model_serializer(mode="wrap")
    def _sans_etudiant_vide(self, handler) -> dict[str, Any]:
        donnees = handler(self)
        if donnees.get("etudiant") is None:
            donnees.pop("etudiant", None)
        return donnees


class StatModuleOut(Schema):
    module_id: str
    module: str
    absences: int
    seances: int
    seuil: int


class AccueilEtudiantOut(Schema):
    groupe: str
    assiduite: float = Field(ge=0, le=1)
    absences: int
    seances: int
    serie: int
    semaine: list[JourEtat] = Field(min_length=6, max_length=6)
    prochaine_seance: SeanceOut | None = None
    stats_modules: list[StatModuleOut]
    non_lues: int
