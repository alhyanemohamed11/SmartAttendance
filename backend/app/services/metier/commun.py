"""Outils partagés par les services métier."""

import re
import unicodedata
from dataclasses import dataclass, field
from datetime import date, datetime, time, timedelta, timezone
from typing import Any, Callable, Iterable, TypeVar
from zoneinfo import ZoneInfo

from ...errors import ApiError
from ...repositories.comptes import Comptes
from ...repositories.demo import nom_professeur
from ...repositories.depot import Depot, Document, Lot
from ...repositories.profils import CHAMPS_ETUDIANT, Profil  # noqa: F401 (réexport)
from ...schemas.communs import Role
from ..emails import EmailDesactive, EnvoiEmail
from ..interfaces import Pagination

T = TypeVar("T")



def _maintenant() -> datetime:
    return datetime.now(timezone.utc)


@dataclass
class Contexte:
    """Ce dont les services ont besoin : données, comptes, fuseau, horloge, emails."""

    depot: Depot
    comptes: Comptes
    fuseau: str = "Africa/Casablanca"
    parametres_defaut: dict[str, Any] = field(default_factory=dict)
    horloge: Callable[[], datetime] = _maintenant
    emails: EnvoiEmail = field(default_factory=EmailDesactive)

    @property
    def tz(self) -> ZoneInfo:
        return ZoneInfo(self.fuseau)

    def maintenant(self) -> datetime:
        return self.horloge().astimezone(timezone.utc)

    def jour(self, d: datetime) -> date:
        """Jour métier (fuseau de l'établissement) d'un instant."""
        return d.astimezone(self.tz).date()

    def bornes_jour(self, j: date) -> tuple[datetime, datetime]:
        debut = datetime.combine(j, time.min, self.tz).astimezone(timezone.utc)
        return debut, datetime.combine(j + timedelta(days=1), time.min, self.tz).astimezone(timezone.utc)

    def semaine(self) -> list[date]:
        """Lundi à samedi de la semaine en cours."""
        aujourdhui = self.jour(self.maintenant())
        lundi = aujourdhui - timedelta(days=aujourdhui.weekday())
        return [lundi + timedelta(days=i) for i in range(6)]


# ------------------------------------------------------------------ Erreurs

def introuvable(quoi: str = "Ressource") -> ApiError:
    return ApiError(404, "introuvable", f"{quoi} introuvable.")


def refuse(message: str = "Accès refusé.") -> ApiError:
    return ApiError(403, "acces_refuse", message)


def invalide(message: str) -> ApiError:
    return ApiError(422, "validation_echouee", message)


def conflit(code: str, message: str) -> ApiError:
    return ApiError(409, code, message)


# ------------------------------------------------------------------ Divers

def paginer(elements: list[T], p: Pagination) -> list[T]:
    return elements[p.offset:p.offset + p.limit]


def slug(code: str) -> str:
    """`SIT2-G1` → `sit2-g1` (identifiant déterministe, CONTRAT_FIRESTORE §2.2)."""
    return re.sub(r"[^a-z0-9]+", "-", sans_accents(code).lower()).strip("-")


def sans_accents(texte: str) -> str:
    return "".join(c for c in unicodedata.normalize("NFD", texte) if unicodedata.category(c) != "Mn")


def correspond(q: str | None, *valeurs: str | None) -> bool:
    """Recherche simple, insensible à la casse et aux accents."""
    if not q:
        return True
    aiguille = sans_accents(q).casefold().strip()
    return any(aiguille in sans_accents(v or "").casefold() for v in valeurs)


def nom_court(u: Document) -> str:
    """« N. Berrada »."""
    return f"{(u.get('prenom') or '?')[:1]}. {u.get('nom', '')}"


def est(demandeur: Profil, *roles: Role) -> bool:
    return demandeur.role in roles


def journaliser(ctx: Contexte, lot: Lot, demandeur: Profil, type: str, action: str, texte: str,
                details: dict[str, Any] | None = None) -> None:
    """Action sensible (CONTRAT_API.md §2.5). Jamais de donnée biométrique."""
    lot.creer("journaux", ctx.depot.nouvel_id("journaux"), {
        "type": type, "action": action, "acteur_id": demandeur.id,
        "acteur_role": demandeur.role.value, "texte": texte, "details": details or {},
        "cree_le": ctx.maintenant(),
    })


def notifier(ctx: Contexte, lot: Lot, utilisateur_id: str, type: str, titre: str, message: str,
             ref: dict[str, str] | None = None) -> None:
    lot.creer("notifications", ctx.depot.nouvel_id("notifications"), {
        "utilisateur_id": utilisateur_id, "type": type, "titre": titre, "message": message,
        "lue": False, "ref": ref or {}, "cree_le": ctx.maintenant(),
    })


def index(paires: Iterable[tuple[str, Document]]) -> dict[str, Document]:
    return dict(paires)
