"""Utilisateurs (CONTRAT_API.md §3.2)."""

from fastapi import APIRouter, Response, status

from ..errors import ApiError
from ..deps import Admin, AdminOuProf, PaginationDep, ServicesDep
from ..schemas.communs import Role
from ..schemas.utilisateurs import (
    EtudiantOut,
    UtilisateurCree,
    UtilisateurCreate,
    UtilisateurOut,
    UtilisateurUpdate,
)

router = APIRouter(prefix="/api", tags=["utilisateurs"])


@router.get("/utilisateurs", response_model=list[UtilisateurOut])
def lister_utilisateurs(admin: Admin, services: ServicesDep, page: PaginationDep,
                        role: Role | None = None, q: str | None = None,
                        groupe_id: str | None = None, actif: bool | None = None):
    return services.utilisateurs.lister(admin, role=role, q=q, groupe_id=groupe_id,
                                        actif=actif, pagination=page)


@router.post("/utilisateurs", response_model=UtilisateurCree, status_code=status.HTTP_201_CREATED,
             response_model_exclude_unset=True)
def creer_utilisateur(donnees: UtilisateurCreate, admin: Admin, services: ServicesDep):
    """Crée le compte Firebase et le profil. `mot_de_passe_temporaire` n'est
    renvoyé que s'il a été généré."""
    return services.utilisateurs.creer(admin, donnees)


@router.get("/utilisateurs/{id}", response_model=UtilisateurOut)
def detail_utilisateur(id: str, admin: Admin, services: ServicesDep):
    return services.utilisateurs.detail(admin, id)


@router.patch("/utilisateurs/{id}", response_model=UtilisateurOut)
def modifier_utilisateur(id: str, donnees: UtilisateurUpdate, admin: Admin, services: ServicesDep):
    return services.utilisateurs.modifier(admin, id, donnees)


@router.delete("/utilisateurs/{id}/definitif", status_code=status.HTTP_204_NO_CONTENT)
def supprimer_compte(id: str, admin: Admin, services: ServicesDep, confirmer: bool = False) -> Response:
    if not confirmer:
        raise ApiError(409, "confirmation_requise", "Confirmez la suppression définitive.")
    services.utilisateurs.supprimer_definitivement(admin, id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.delete("/utilisateurs/{id}", status_code=status.HTTP_204_NO_CONTENT)
def desactiver_utilisateur(id: str, admin: Admin, services: ServicesDep) -> Response:
    """Désactivation logique (`actif=false`), jamais d'effacement."""
    services.utilisateurs.desactiver(admin, id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/etudiants", response_model=list[EtudiantOut])
def lister_etudiants(demandeur: AdminOuProf, services: ServicesDep, page: PaginationDep,
                     groupe_id: str | None = None, q: str | None = None, enrole: bool | None = None):
    """Admin : tous ; professeur : étudiants de ses groupes (filtré par le service)."""
    return services.utilisateurs.etudiants(demandeur, groupe_id=groupe_id, q=q,
                                           enrole=enrole, pagination=page)
