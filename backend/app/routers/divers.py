"""Notifications, tableau de bord, journal, paramètres (CONTRAT_API.md §3.7)."""

from fastapi import APIRouter, Response, status

from ..deps import Admin, AdminOuProf, PaginationDep, ServicesDep, Tous
from ..schemas.communs import JournalType
from ..schemas.divers import DashboardOut, JournalOut, NotificationOut, Parametres

router = APIRouter(prefix="/api")
_204 = status.HTTP_204_NO_CONTENT


@router.get("/notifications", response_model=list[NotificationOut], tags=["notifications"])
def lister_notifications(demandeur: Tous, services: ServicesDep, page: PaginationDep,
                         non_lues: bool = False):
    return services.notifications.lister(demandeur, non_lues=non_lues, pagination=page)


@router.post("/notifications/lire-tout", status_code=_204, tags=["notifications"])
def lire_toutes(demandeur: Tous, services: ServicesDep) -> Response:
    services.notifications.lire_tout(demandeur)
    return Response(status_code=_204)


@router.post("/notifications/{id}/lire", status_code=_204, tags=["notifications"])
def lire_notification(id: str, demandeur: Tous, services: ServicesDep) -> Response:
    services.notifications.lire(demandeur, id)
    return Response(status_code=_204)


@router.get("/admin/dashboard", response_model=DashboardOut, tags=["administration"])
def dashboard(admin: Admin, services: ServicesDep):
    return services.admin.dashboard(admin)


@router.get("/admin/journaux", response_model=list[JournalOut], tags=["administration"])
def journaux(admin: Admin, services: ServicesDep, page: PaginationDep,
             type: JournalType | None = None):
    return services.admin.journaux(admin, type=type, pagination=page)


@router.get("/parametres", response_model=Parametres, tags=["paramètres"])
def lire_parametres(demandeur: AdminOuProf, services: ServicesDep):
    return services.parametres.lire(demandeur)


@router.put("/parametres", response_model=Parametres, tags=["paramètres"])
def enregistrer_parametres(parametres: Parametres, admin: Admin, services: ServicesDep):
    """Contraintes vérifiées par le schéma (422 `validation_echouee`)."""
    return services.parametres.enregistrer(admin, parametres)
