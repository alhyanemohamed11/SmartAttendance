"""Séances et appel (CONTRAT_API.md §4.3 à §4.5)."""

from pydantic import Field, model_validator

from .communs import AppelMode, DateUTC, PresenceStatut, Schema, StatutFinal


class SeanceOut(Schema):
    id: str
    module_id: str
    module: str
    groupe_id: str
    groupe: str
    professeur_id: str
    professeur: str
    salle: str
    debut: DateUTC
    fin: DateUTC
    effectif: int
    presents: int | None = None
    mode: AppelMode | None = None
    validee: bool


class SeanceCreate(Schema):
    """`professeur_id` : obligatoire pour un admin, ignoré pour un professeur.
    Les règles d'affectation, de durée (≤ 6 h, même jour métier) et de
    conflit horaire sont vérifiées par le service."""

    module_id: str = Field(min_length=1)
    groupe_id: str = Field(min_length=1)
    professeur_id: str | None = Field(default=None, min_length=1)
    salle: str = Field(min_length=1, max_length=50)
    debut: DateUTC
    fin: DateUTC

    @model_validator(mode="after")
    def _fin_apres_debut(self) -> "SeanceCreate":
        if self.fin <= self.debut:
            raise ValueError("fin doit être postérieure à debut")
        return self


class SeanceUpdate(Schema):
    salle: str | None = Field(default=None, min_length=1, max_length=50)
    debut: DateUTC | None = None
    fin: DateUTC | None = None

    @model_validator(mode="after")
    def _fin_apres_debut(self) -> "SeanceUpdate":
        if self.debut and self.fin and self.fin <= self.debut:
            raise ValueError("fin doit être postérieure à debut")
        return self


class AppelEtudiantOut(Schema):
    id: str
    prenom: str
    nom: str
    matricule: str
    avatar_index: int = 0
    enrole_visage: bool
    enrole_voix: bool
    statut: PresenceStatut = PresenceStatut.absent


class AppelOut(Schema):
    seance: SeanceOut
    mode: AppelMode | None = None
    etudiants: list[AppelEtudiantOut]


class StatutBrouillon(Schema):
    etudiant_id: str = Field(min_length=1)
    statut: PresenceStatut


class BrouillonIn(Schema):
    """Corps de `PUT /api/seances/{id}/appel`."""

    mode: AppelMode
    statuts: list[StatutBrouillon]


class StatutValidation(Schema):
    etudiant_id: str = Field(min_length=1)
    # Le contrat exige 422 `statut_non_final` (et non `validation_echouee`)
    # pour `a_verifier` / `non_reconnu` : le statut est donc accepté ici et
    # contrôlé par la route.
    statut: PresenceStatut
    score: float | None = None


class ValiderRequest(Schema):
    seance_id: str = Field(min_length=1)
    mode: AppelMode
    statuts: list[StatutValidation]

    @property
    def est_definitif(self) -> bool:
        finaux = {s.value for s in StatutFinal}
        return all(s.statut.value in finaux for s in self.statuts)


class ValiderOut(Schema):
    seance: SeanceOut
    presents: int
    absents: int
    absences_creees: int
    notifications_envoyees: int
