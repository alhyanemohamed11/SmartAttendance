"""Registre des services branchés sur l'application."""

from dataclasses import dataclass, field
from typing import Any

from ..errors import ApiError


class NonImplemente:
    """Service pas encore branché : toute méthode répond 501.

    `IAService` est l'exception : par défaut il répond 503
    `service_ia_indisponible`, ce que le mobile sait déjà gérer (bascule sur
    l'appel manuel).
    """

    def __init__(self, domaine: str) -> None:
        self._domaine = domaine

    def __getattr__(self, methode: str) -> Any:
        if methode.startswith("_"):
            raise AttributeError(methode)

        def _non_implemente(*_args: Any, **_kwargs: Any) -> Any:
            raise ApiError(
                501,
                "non_implemente",
                f"Fonctionnalité pas encore disponible ({self._domaine}.{methode}).",
            )

        return _non_implemente


class IAIndisponible:
    def __getattr__(self, methode: str) -> Any:
        if methode.startswith("_"):
            raise AttributeError(methode)

        def _indisponible(*_args: Any, **_kwargs: Any) -> Any:
            raise ApiError(
                503,
                "service_ia_indisponible",
                "Le service de reconnaissance est indisponible. Utilisez l'appel manuel.",
            )

        return _indisponible


def _defaut(domaine: str):
    return field(default_factory=lambda: NonImplemente(domaine))


@dataclass
class Services:
    """Un attribut par domaine. P3 remplace chaque `NonImplemente` par son
    implémentation (dans `create_app`)."""

    utilisateurs: Any = _defaut("utilisateurs")
    referentiel: Any = _defaut("referentiel")
    seances: Any = _defaut("seances")
    absences: Any = _defaut("absences")
    reclamations: Any = _defaut("reclamations")
    notifications: Any = _defaut("notifications")
    admin: Any = _defaut("admin")
    parametres: Any = _defaut("parametres")
    ia: Any = field(default_factory=IAIndisponible)
