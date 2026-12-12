"""Services métier (P3).

Les routeurs (P2) valident les entrées, vérifient le rôle puis appellent ces
services. Chaque service reçoit le `demandeur` (profil authentifié) pour
appliquer les règles d'accès fines : un professeur n'accède qu'à ses séances,
un étudiant qu'à ses propres données (CONTRAT_API.md §2).

Tant qu'un service n'est pas branché, `NonImplemente` répond 501
`non_implemente` : la route existe, est documentée et testée.
"""

from .interfaces import (
    AbsencesService,
    AdminService,
    IAService,
    NotificationsService,
    Pagination,
    ParametresService,
    ReclamationsService,
    ReferentielService,
    SeancesService,
    UtilisateursService,
)
from .registre import NonImplemente, Services

__all__ = [
    "AbsencesService",
    "AdminService",
    "IAService",
    "NonImplemente",
    "NotificationsService",
    "Pagination",
    "ParametresService",
    "ReclamationsService",
    "ReferentielService",
    "SeancesService",
    "Services",
    "UtilisateursService",
]
