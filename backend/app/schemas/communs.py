"""Types et énumérations partagés (CONTRAT_FIRESTORE.md §6, CONTRAT_API.md §1)."""

from datetime import datetime, timezone
from enum import Enum
from typing import Annotated

from pydantic import AfterValidator, BaseModel, ConfigDict


class Schema(BaseModel):
    """Base des schémas : champs inconnus refusés (422) en entrée comme en
    sortie, pour qu'aucun champ hors contrat (embeddings…) ne circule."""

    model_config = ConfigDict(extra="forbid")


def _utc(d: datetime) -> datetime:
    if d.tzinfo is None:
        raise ValueError("la date doit préciser son fuseau (ex. 2026-12-11T08:30:00Z)")
    return d.astimezone(timezone.utc)


DateUTC = Annotated[datetime, AfterValidator(_utc)]
"""Date ISO 8601 avec fuseau, ramenée en UTC (sérialisée `…Z`)."""


class Role(str, Enum):
    admin = "admin"
    professeur = "professeur"
    etudiant = "etudiant"


class AppelMode(str, Enum):
    manuel = "manuel"
    visage = "visage"
    voix = "voix"
    combine = "combine"


class PresenceStatut(str, Enum):
    present = "present"
    a_verifier = "a_verifier"
    non_reconnu = "non_reconnu"
    absent = "absent"


class StatutFinal(str, Enum):
    """Seuls statuts acceptés à la validation de l'appel."""

    present = "present"
    absent = "absent"


class StatutIA(str, Enum):
    """L'IA ne propose jamais `absent` (CONTRAT_API.md §5.2)."""

    present = "present"
    a_verifier = "a_verifier"
    non_reconnu = "non_reconnu"


class AbsenceStatut(str, Enum):
    non_justifiee = "non_justifiee"
    en_reclamation = "en_reclamation"
    justifiee = "justifiee"


class ReclamationStatut(str, Enum):
    en_attente = "en_attente"
    acceptee = "acceptee"
    refusee = "refusee"


class Decision(str, Enum):
    acceptee = "acceptee"
    refusee = "refusee"


class NotifType(str, Enum):
    absence = "absence"
    reclamation = "reclamation"
    rappel = "rappel"
    systeme = "systeme"


class JournalType(str, Enum):
    validation = "validation"
    enrolement = "enrolement"
    compte = "compte"
    reclamation = "reclamation"


class JourEtat(str, Enum):
    present = "present"
    absent = "absent"
    aujourdhui = "aujourdhui"
    a_venir = "a_venir"
    libre = "libre"


class Motif(str, Enum):
    maladie = "maladie"
    erreur_reconnaissance = "erreur_reconnaissance"
    retard_justifie = "retard_justifie"
    autre = "autre"


class Modalite(str, Enum):
    visage = "visage"
    voix = "voix"


class Metrique(str, Enum):
    distance_euclidienne = "distance_euclidienne"
    similarite_cosinus = "similarite_cosinus"
    confiance_fusion = "confiance_fusion"


class SeanceStatut(str, Enum):
    planifiee = "planifiee"
    validee = "validee"
