"""Référentiel : filières, groupes, modules, affectations (CONTRAT_API.md §3.3)."""

from fastapi import APIRouter, Response, status

from ..deps import Admin, AdminOuProf, PaginationDep, ServicesDep, Tous
from ..schemas.referentiel import (
    AffectationCreate,
    AffectationOut,
    FiliereCreate,
    FiliereOut,
    FiliereUpdate,
    GroupeCreate,
    GroupeOut,
    GroupeUpdate,
    ModuleCreate,
    ModuleOut,
    ModuleUpdate,
)

router = APIRouter(prefix="/api", tags=["référentiel"])
_201 = status.HTTP_201_CREATED
_204 = status.HTTP_204_NO_CONTENT


# ------------------------------------------------------------------ Filières
@router.get("/filieres", response_model=list[FiliereOut])
def lister_filieres(demandeur: Tous, services: ServicesDep, page: PaginationDep):
    return services.referentiel.filieres(demandeur, page)


@router.post("/filieres", response_model=FiliereOut, status_code=_201)
def creer_filiere(donnees: FiliereCreate, admin: Admin, services: ServicesDep):
    return services.referentiel.creer_filiere(admin, donnees)


@router.patch("/filieres/{id}", response_model=FiliereOut)
def modifier_filiere(id: str, donnees: FiliereUpdate, admin: Admin, services: ServicesDep):
    return services.referentiel.modifier_filiere(admin, id, donnees)


@router.delete("/filieres/{id}", status_code=_204)
def supprimer_filiere(id: str, admin: Admin, services: ServicesDep) -> Response:
    """409 `ressource_referencee` si un groupe ou un module l'utilise."""
    services.referentiel.supprimer_filiere(admin, id)
    return Response(status_code=_204)


# ------------------------------------------------------------------- Groupes
@router.get("/groupes", response_model=list[GroupeOut])
def lister_groupes(demandeur: Tous, services: ServicesDep, page: PaginationDep,
                   filiere_id: str | None = None):
    return services.referentiel.groupes(demandeur, filiere_id=filiere_id, pagination=page)


@router.post("/groupes", response_model=GroupeOut, status_code=_201)
def creer_groupe(donnees: GroupeCreate, admin: Admin, services: ServicesDep):
    return services.referentiel.creer_groupe(admin, donnees)


@router.patch("/groupes/{id}", response_model=GroupeOut)
def modifier_groupe(id: str, donnees: GroupeUpdate, admin: Admin, services: ServicesDep):
    return services.referentiel.modifier_groupe(admin, id, donnees)


@router.delete("/groupes/{id}", status_code=_204)
def supprimer_groupe(id: str, admin: Admin, services: ServicesDep) -> Response:
    services.referentiel.supprimer_groupe(admin, id)
    return Response(status_code=_204)


# ------------------------------------------------------------------- Modules
@router.get("/modules", response_model=list[ModuleOut])
def lister_modules(demandeur: Tous, services: ServicesDep, page: PaginationDep,
                   filiere_id: str | None = None):
    return services.referentiel.modules(demandeur, filiere_id=filiere_id, pagination=page)


@router.post("/modules", response_model=ModuleOut, status_code=_201)
def creer_module(donnees: ModuleCreate, admin: Admin, services: ServicesDep):
    return services.referentiel.creer_module(admin, donnees)


@router.patch("/modules/{id}", response_model=ModuleOut)
def modifier_module(id: str, donnees: ModuleUpdate, admin: Admin, services: ServicesDep):
    return services.referentiel.modifier_module(admin, id, donnees)


@router.delete("/modules/{id}", status_code=_204)
def supprimer_module(id: str, admin: Admin, services: ServicesDep) -> Response:
    services.referentiel.supprimer_module(admin, id)
    return Response(status_code=_204)


# -------------------------------------------------------------- Affectations
@router.get("/affectations", response_model=list[AffectationOut])
def lister_affectations(demandeur: AdminOuProf, services: ServicesDep, page: PaginationDep,
                        professeur_id: str | None = None, groupe_id: str | None = None):
    """Professeur : uniquement les siennes (filtré par le service)."""
    return services.referentiel.affectations(demandeur, professeur_id=professeur_id,
                                             groupe_id=groupe_id, pagination=page)


@router.post("/affectations", response_model=AffectationOut, status_code=_201)
def creer_affectation(donnees: AffectationCreate, admin: Admin, services: ServicesDep):
    return services.referentiel.creer_affectation(admin, donnees)


@router.delete("/affectations/{id}", status_code=_204)
def supprimer_affectation(id: str, admin: Admin, services: ServicesDep) -> Response:
    """409 si des séances existent pour cette affectation."""
    services.referentiel.supprimer_affectation(admin, id)
    return Response(status_code=_204)
