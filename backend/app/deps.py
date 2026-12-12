"""Dépendances FastAPI : utilisateur courant et contrôle des rôles."""

from typing import Annotated

from fastapi import Depends, Query, Request

from .auth.tokens import TokenVerifier
from .errors import (
    acces_refuse,
    compte_desactive,
    non_authentifie,
    profil_introuvable,
)
from .repositories.profils import Profil, ProfilInvalide, ProfilRepository
from .schemas.communs import Role
from .services import Pagination, Services


def get_token_verifier(request: Request) -> TokenVerifier:
    return request.app.state.token_verifier


def get_profil_repository(request: Request) -> ProfilRepository:
    return request.app.state.profils


def _bearer(request: Request) -> str:
    entete = request.headers.get("Authorization", "")
    schema, _, jeton = entete.partition(" ")
    if schema.lower() != "bearer" or not jeton.strip():
        raise non_authentifie()
    return jeton.strip()


def utilisateur_courant(
    request: Request,
    verifier: Annotated[TokenVerifier, Depends(get_token_verifier)],
    profils: Annotated[ProfilRepository, Depends(get_profil_repository)],
) -> Profil:
    """Jeton vérifié → `utilisateurs/{uid}` → compte actif."""
    uid = verifier.uid(_bearer(request))
    try:
        profil = profils.profil(uid)
    except ProfilInvalide:
        raise profil_introuvable()
    if profil is None:
        raise profil_introuvable()
    if not profil.actif:
        raise compte_desactive()
    request.state.uid = uid  # pour la journalisation
    return profil


UtilisateurCourant = Annotated[Profil, Depends(utilisateur_courant)]


def exiger_roles(*roles: Role):
    """Dépendance : refuse (403 `acces_refuse`) les autres rôles.

    Exemple : `@router.get(..., dependencies=[Depends(exiger_roles(Role.admin))])`
    ou `profil: Annotated[Profil, Depends(exiger_roles(Role.admin))]`.
    """

    def _verifier(profil: UtilisateurCourant) -> Profil:
        if profil.role not in roles:
            raise acces_refuse()
        return profil

    return _verifier


# ------------------------------------------------------------ Services, pagination

def get_services(request: Request) -> Services:
    return request.app.state.services


ServicesDep = Annotated[Services, Depends(get_services)]


def pagination(
    limit: Annotated[int, Query(ge=1, le=500, description="Nombre maximal d'éléments")] = 100,
    offset: Annotated[int, Query(ge=0, description="Éléments à sauter")] = 0,
) -> Pagination:
    """Pagination commune des listes (CONTRAT_API.md §1)."""
    return Pagination(limit=limit, offset=offset)


PaginationDep = Annotated[Pagination, Depends(pagination)]

# Raccourcis de rôles (A = admin, P = professeur, E = étudiant)
Admin = Annotated[Profil, Depends(exiger_roles(Role.admin))]
Prof = Annotated[Profil, Depends(exiger_roles(Role.professeur))]
Etudiant = Annotated[Profil, Depends(exiger_roles(Role.etudiant))]
AdminOuProf = Annotated[Profil, Depends(exiger_roles(Role.admin, Role.professeur))]
Tous = Annotated[Profil, Depends(exiger_roles(Role.admin, Role.professeur, Role.etudiant))]
