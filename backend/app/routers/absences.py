"""Absences et accueil étudiant (CONTRAT_API.md §3.5)."""

from fastapi import APIRouter

from ..deps import Etudiant, PaginationDep, ServicesDep, Tous
from ..repositories.profils import Profil
from ..schemas.absences import AbsenceOut, AccueilEtudiantOut
from ..schemas.communs import AbsenceStatut, Role

router = APIRouter(prefix="/api", tags=["absences"])


def _pour(demandeur: Profil, absence: AbsenceOut) -> AbsenceOut:
    # `etudiant` n'est renvoyé qu'aux rôles A et P (garantie du contrat,
    # appliquée ici quel que soit le service).
    if demandeur.role is Role.etudiant and absence.etudiant is not None:
        return absence.model_copy(update={"etudiant": None})
    return absence


@router.get("/absences", response_model=list[AbsenceOut])
def lister_absences(demandeur: Tous, services: ServicesDep, page: PaginationDep,
                    seance_id: str | None = None, etudiant_id: str | None = None,
                    statut: AbsenceStatut | None = None):
    """E : les siennes ; P : celles de ses séances ; A : toutes."""
    absences = services.absences.lister(demandeur, seance_id=seance_id, etudiant_id=etudiant_id,
                                        statut=statut, pagination=page)
    return [_pour(demandeur, AbsenceOut.model_validate(a)) for a in absences]


@router.get("/absences/{id}", response_model=AbsenceOut)
def detail_absence(id: str, demandeur: Tous, services: ServicesDep):
    return _pour(demandeur, AbsenceOut.model_validate(services.absences.detail(demandeur, id)))


@router.get("/me/accueil", response_model=AccueilEtudiantOut)
def accueil_etudiant(etudiant: Etudiant, services: ServicesDep):
    return services.absences.accueil(etudiant)
