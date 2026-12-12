"""Notifications, journal, tableau de bord, paramètres (CONTRAT_API.md §4.8)."""

from pydantic import Field, model_validator

from .communs import DateUTC, JournalType, NotifType, Schema


class NotificationOut(Schema):
    id: str
    type: NotifType
    titre: str
    message: str
    date: DateUTC
    lue: bool


class JournalOut(Schema):
    type: JournalType
    texte: str
    date: DateUTC


class GroupeStatOut(Schema):
    libelle: str
    filiere: str
    effectif: int
    taux: float = Field(ge=0, le=1)


class EnrolementGroupeOut(Schema):
    groupe_id: str
    groupe: str
    enroles: int
    total: int


class DashboardOut(Schema):
    taux_global: float = Field(ge=0, le=1)
    taux_semaine: list[float]
    etudiants: int
    professeurs: int
    seances_semaine: int
    reclamations_en_attente: int
    groupes: list[GroupeStatOut]
    enrolement: list[EnrolementGroupeOut]
    journal: list[JournalOut]


class Parametres(Schema):
    """`ParametresOut` = `ParametresIn` (PUT)."""

    seuil_bas: float
    seuil_haut: float
    voix_seuil_present: float = Field(ge=0, le=1)
    voix_seuil_verifier: float = Field(ge=0, le=1)
    poids_visage: float = Field(ge=0, le=1)
    poids_voix: float = Field(ge=0, le=1)
    seuil_absences: int = Field(ge=1)

    @model_validator(mode="after")
    def _contraintes(self) -> "Parametres":
        if not (0.5 <= self.seuil_bas < self.seuil_haut <= 1.5):
            raise ValueError("il faut 0,5 ≤ seuil_bas < seuil_haut ≤ 1,5")
        if self.voix_seuil_verifier >= self.voix_seuil_present:
            raise ValueError("voix_seuil_verifier doit être inférieur à voix_seuil_present")
        if abs(self.poids_visage + self.poids_voix - 1) > 1e-6:
            raise ValueError("poids_visage + poids_voix doit valoir 1")
        return self
