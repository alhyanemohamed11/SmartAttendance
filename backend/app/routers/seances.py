"""Séances et appel (CONTRAT_API.md §3.4)."""

from datetime import date as Date

from fastapi import APIRouter, Response, status

from ..deps import AdminOuProf, PaginationDep, Prof, ServicesDep, Tous
from ..errors import ApiError
from ..schemas.communs import SeanceStatut
from ..schemas.seances import (
    AppelOut,
    BrouillonIn,
    SeanceCreate,
    SeanceOut,
    SeanceUpdate,
    ValiderOut,
    ValiderRequest,
)

router = APIRouter(prefix="/api", tags=["séances et appel"])


@router.get("/seances", response_model=list[SeanceOut])
def lister_seances(demandeur: Tous, services: ServicesDep, page: PaginationDep,
                   date: Date | None = None, du: Date | None = None, au: Date | None = None,
                   statut: SeanceStatut | None = None, professeur_id: str | None = None,
                   groupe_id: str | None = None):
    """P : les siennes ; E : celles de son groupe ; A : toutes.
    `date=YYYY-MM-DD` (fuseau métier) ; `statut=validee` = historique."""
    return services.seances.lister(demandeur, date=date, du=du, au=au, statut=statut,
                                   professeur_id=professeur_id, groupe_id=groupe_id,
                                   pagination=page)


@router.post("/seances", response_model=SeanceOut, status_code=status.HTTP_201_CREATED)
def creer_seance(donnees: SeanceCreate, demandeur: AdminOuProf, services: ServicesDep):
    return services.seances.creer(demandeur, donnees)


@router.get("/seances/{id}", response_model=SeanceOut)
def detail_seance(id: str, demandeur: Tous, services: ServicesDep):
    return services.seances.detail(demandeur, id)


@router.patch("/seances/{id}", response_model=SeanceOut)
def modifier_seance(id: str, donnees: SeanceUpdate, demandeur: AdminOuProf, services: ServicesDep):
    """409 `seance_deja_validee` si la séance est validée."""
    return services.seances.modifier(demandeur, id, donnees)


@router.delete("/seances/{id}", status_code=status.HTTP_204_NO_CONTENT)
def supprimer_seance(id: str, demandeur: AdminOuProf, services: ServicesDep,
                     confirmer_validee: bool = False) -> Response:
    """Une séance validée exige une confirmation explicite de l'administrateur."""
    services.seances.supprimer(demandeur, id, confirmer_validee=confirmer_validee)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/seances/{id}/appel", response_model=AppelOut)
def lire_appel(id: str, prof: Prof, services: ServicesDep):
    """Liste d'appel : séance, étudiants du groupe et brouillon éventuel."""
    return services.seances.appel(prof, id)


@router.put("/seances/{id}/appel", response_model=AppelOut)
def enregistrer_brouillon(id: str, brouillon: BrouillonIn, prof: Prof, services: ServicesDep):
    return services.seances.enregistrer_brouillon(prof, id, brouillon)


@router.post("/absences/valider", response_model=ValiderOut)
def valider_appel(requete: ValiderRequest, prof: Prof, services: ServicesDep):
    """Valide l'appel : seuls `present` et `absent` sont acceptés, le
    professeur tranche les cas `a_verifier` et `non_reconnu`."""
    if not requete.est_definitif:
        raise ApiError(
            422,
            "statut_non_final",
            "Tranchez les étudiants « à vérifier » et « non reconnus » avant de valider.",
        )
    return services.seances.valider(prof, requete)
