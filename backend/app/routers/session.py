"""Session (CONTRAT_API.md §3.1)."""

import logging

from fastapi import APIRouter

from ..deps import UtilisateurCourant
from ..schemas.utilisateurs import UtilisateurOut

router = APIRouter(prefix="/api", tags=["session"])
journal = logging.getLogger("smartattendance.journal")


@router.post("/session", response_model=UtilisateurOut)
def ouvrir_session(profil: UtilisateurCourant) -> UtilisateurOut:
    """Appelé juste après la connexion Firebase : vérifie le jeton et renvoie
    le profil. Le rôle vient d'ici, jamais du client."""
    journal.info("session_ouverte uid=%s role=%s", profil.id, profil.role.value)
    return profil.to_out()


@router.get("/me", response_model=UtilisateurOut)
def moi(profil: UtilisateurCourant) -> UtilisateurOut:
    """Profil courant (restauration de session au démarrage du mobile)."""
    return profil.to_out()
