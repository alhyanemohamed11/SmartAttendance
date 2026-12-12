"""Réclamations (CONTRAT_API.md §3.6)."""

from fastapi import APIRouter, status

from ..deps import Admin, Etudiant, PaginationDep, ServicesDep, Tous
from ..schemas.communs import ReclamationStatut
from ..schemas.reclamations import ReclamationCreate, ReclamationOut, TraiterRequest

router = APIRouter(prefix="/api", tags=["réclamations"])


@router.post("/reclamations", response_model=ReclamationOut, status_code=status.HTTP_201_CREATED)
def deposer_reclamation(donnees: ReclamationCreate, etudiant: Etudiant, services: ServicesDep):
    """Sur une de ses absences `non_justifiee` ; une seule par absence."""
    return services.reclamations.deposer(etudiant, donnees)


@router.get("/reclamations", response_model=list[ReclamationOut])
def lister_reclamations(demandeur: Tous, services: ServicesDep, page: PaginationDep,
                        statut: ReclamationStatut | None = None):
    """A : toutes ; E : les siennes ; P : lecture seule, ses séances."""
    return services.reclamations.lister(demandeur, statut=statut, pagination=page)


@router.get("/reclamations/{id}", response_model=ReclamationOut)
def detail_reclamation(id: str, demandeur: Tous, services: ServicesDep):
    """`id` = `absence_id`."""
    return services.reclamations.detail(demandeur, id)


@router.post("/reclamations/{id}/traiter", response_model=ReclamationOut)
def traiter_reclamation(id: str, requete: TraiterRequest, admin: Admin, services: ServicesDep):
    """409 `reclamation_deja_traitee` si elle a déjà été traitée."""
    return services.reclamations.traiter(admin, id, requete)
