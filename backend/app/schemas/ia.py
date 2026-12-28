"""Enrôlement et reconnaissance (CONTRAT_API.md §5)."""

from pydantic import Field

from .communs import AppelMode, Metrique, Modalite, Schema, StatutIA


class EnrolementOut(Schema):
    etudiant_id: str
    modalite: Modalite
    enrole: bool
    nb_echantillons: int
    qualite: float | None = None


class ResultatReconnaissance(Schema):
    etudiant_id: str
    statut: StatutIA
    score: float | None = None


class ReconnaissanceOut(Schema):
    seance_id: str
    mode: AppelMode = Field(description="visage | voix | combine")
    metrique: Metrique
    # visage : {bas, haut} ; voix et combinée : {present, verifier}
    seuils: dict[str, float]
    nb_photos: int = 0
    nb_visages_detectes: int = 0
    resultats: list[ResultatReconnaissance]


class ReconnaissanceSegmentOut(Schema):
    """Résultat non persistant d'un segment de l'appel vocal continu."""

    seance_id: str
    mode: AppelMode = AppelMode.voix
    metrique: Metrique = Metrique.similarite_cosinus
    seuils: dict[str, float]
    resultats: list[ResultatReconnaissance]
