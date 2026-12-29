
"""Contrats Python des services métier et IA."""

from dataclasses import dataclass
from datetime import date
from typing import Protocol

from ..repositories.profils import Profil
from ..schemas.absences import AbsenceOut, AccueilEtudiantOut
from ..schemas.communs import (
    AbsenceStatut,
    JournalType,
    ReclamationStatut,
    Role,
    SeanceStatut,
)
from ..schemas.divers import (
    DashboardOut,
    JournalOut,
    NotificationOut,
    Parametres,
)
from ..schemas.ia import EnrolementOut, ReconnaissanceOut
from ..schemas.reclamations import (
    ReclamationCreate,
    ReclamationOut,
    TraiterRequest,
)
from ..schemas.referentiel import (
    AffectationCreate,
    AffectationOut,
    FiliereCreate,
    FiliereOut,
    FiliereUpdate,
    GroupeCreate,
    GroupeOut,
    GroupeUpdate,
    ModuleCreate,
    ModuleOut,
    ModuleUpdate,
)
from ..schemas.seances import (
    AppelOut,
    BrouillonIn,
    SeanceCreate,
    SeanceOut,
    SeanceUpdate,
    ValiderOut,
    ValiderRequest,
)
from ..schemas.utilisateurs import (
    EtudiantOut,
    UtilisateurCree,
    UtilisateurCreate,
    UtilisateurOut,
    UtilisateurUpdate,
)


@dataclass(frozen=True)
class Pagination:
    limit: int = 100
    offset: int = 0


@dataclass(frozen=True)
class Fichier:
    """Contenu d'un média reçu en multipart."""

    nom: str
    type_mime: str
    contenu: bytes


class UtilisateursService(Protocol):

    def lister(
        self,
        demandeur: Profil,
        *,
        role: Role | None,
        q: str | None,
        groupe_id: str | None,
        actif: bool | None,
        pagination: Pagination,
    ) -> list[UtilisateurOut]: ...

    def creer(
        self,
        demandeur: Profil,
        donnees: UtilisateurCreate,
    ) -> UtilisateurCree: ...

    def detail(
        self, demandeur: Profil, id: str
    ) -> UtilisateurOut: ...

    def modifier(
        self,
        demandeur: Profil,
        id: str,
        donnees: UtilisateurUpdate,
    ) -> UtilisateurOut: ...

    def supprimer_definitivement(self, demandeur: Profil, id: str) -> None: ...

    def desactiver(
        self, demandeur: Profil, id: str
    ) -> None: ...

    def etudiants(
        self,
        demandeur: Profil,
        *,
        groupe_id: str | None,
        q: str | None,
        enrole: bool | None,
        pagination: Pagination,
    ) -> list[EtudiantOut]: ...


class ReferentielService(Protocol):

    def filieres(
        self, demandeur: Profil, pagination: Pagination
    ) -> list[FiliereOut]: ...

    def creer_filiere(
        self, demandeur: Profil, donnees: FiliereCreate
    ) -> FiliereOut: ...

    def modifier_filiere(
        self,
        demandeur: Profil,
        id: str,
        donnees: FiliereUpdate,
    ) -> FiliereOut: ...

    def supprimer_filiere(
        self, demandeur: Profil, id: str
    ) -> None: ...

    def groupes(
        self,
        demandeur: Profil,
        *,
        filiere_id: str | None,
        pagination: Pagination,
    ) -> list[GroupeOut]: ...

    def creer_groupe(
        self, demandeur: Profil, donnees: GroupeCreate
    ) -> GroupeOut: ...

    def modifier_groupe(
        self,
        demandeur: Profil,
        id: str,
        donnees: GroupeUpdate,
    ) -> GroupeOut: ...

    def supprimer_groupe(
        self, demandeur: Profil, id: str
    ) -> None: ...

    def modules(
        self,
        demandeur: Profil,
        *,
        filiere_id: str | None,
        pagination: Pagination,
    ) -> list[ModuleOut]: ...

    def creer_module(
        self, demandeur: Profil, donnees: ModuleCreate
    ) -> ModuleOut: ...

    def modifier_module(
        self,
        demandeur: Profil,
        id: str,
        donnees: ModuleUpdate,
    ) -> ModuleOut: ...

    def supprimer_module(
        self, demandeur: Profil, id: str
    ) -> None: ...

    def affectations(
        self,
        demandeur: Profil,
        *,
        professeur_id: str | None,
        groupe_id: str | None,
        pagination: Pagination,
    ) -> list[AffectationOut]: ...

    def creer_affectation(
        self, demandeur: Profil, donnees: AffectationCreate
    ) -> AffectationOut: ...

    def supprimer_affectation(
        self, demandeur: Profil, id: str
    ) -> None: ...


class SeancesService(Protocol):

    def lister(
        self,
        demandeur: Profil,
        *,
        date: date | None,
        du: date | None,
        au: date | None,
        statut: SeanceStatut | None,
        professeur_id: str | None,
        groupe_id: str | None,
        pagination: Pagination,
    ) -> list[SeanceOut]: ...

    def creer(
        self, demandeur: Profil, donnees: SeanceCreate
    ) -> SeanceOut: ...

    def detail(
        self, demandeur: Profil, id: str
    ) -> SeanceOut: ...

    def modifier(
        self,
        demandeur: Profil,
        id: str,
        donnees: SeanceUpdate,
    ) -> SeanceOut: ...

    def supprimer(
        self, demandeur: Profil, id: str, *, confirmer_validee: bool = False
    ) -> None: ...

    def appel(
        self, demandeur: Profil, id: str
    ) -> AppelOut: ...

    def enregistrer_brouillon(
        self,
        demandeur: Profil,
        id: str,
        brouillon: BrouillonIn,
    ) -> AppelOut: ...

    def valider(
        self,
        demandeur: Profil,
        requete: ValiderRequest,
    ) -> ValiderOut: ...


class AbsencesService(Protocol):

    def lister(
        self,
        demandeur: Profil,
        *,
        seance_id: str | None,
        etudiant_id: str | None,
        statut: AbsenceStatut | None,
        pagination: Pagination,
    ) -> list[AbsenceOut]: ...

    def detail(
        self, demandeur: Profil, id: str
    ) -> AbsenceOut: ...

    def accueil(
        self, demandeur: Profil
    ) -> AccueilEtudiantOut: ...


class ReclamationsService(Protocol):

    def deposer(
        self, demandeur: Profil, donnees: ReclamationCreate
    ) -> ReclamationOut: ...

    def lister(
        self,
        demandeur: Profil,
        *,
        statut: ReclamationStatut | None,
        pagination: Pagination,
    ) -> list[ReclamationOut]: ...

    def detail(
        self, demandeur: Profil, id: str
    ) -> ReclamationOut: ...

    def traiter(
        self,
        demandeur: Profil,
        id: str,
        requete: TraiterRequest,
    ) -> ReclamationOut: ...


class NotificationsService(Protocol):

    def lister(
        self,
        demandeur: Profil,
        *,
        non_lues: bool,
        pagination: Pagination,
    ) -> list[NotificationOut]: ...

    def lire(
        self, demandeur: Profil, id: str
    ) -> None: ...

    def lire_tout(
        self, demandeur: Profil
    ) -> None: ...


class AdminService(Protocol):

    def dashboard(
        self, demandeur: Profil
    ) -> DashboardOut: ...

    def journaux(
        self,
        demandeur: Profil,
        *,
        type: JournalType | None,
        pagination: Pagination,
    ) -> list[JournalOut]: ...


class ParametresService(Protocol):

    def lire(
        self, demandeur: Profil
    ) -> Parametres: ...

    def enregistrer(
        self,
        demandeur: Profil,
        parametres: Parametres,
    ) -> Parametres: ...


class IAService(Protocol):
    """Contrat commun du service IA.

    Le moteur indisponible retourne HTTP 503.
    """

    # Enrôlement facial : photos individuelles.
    def enroler_visage(
        self,
        demandeur: Profil,
        etudiant_id: str,
        photos: list[Fichier],
    ) -> EnrolementOut: ...

    # Enrôlement vocal.
    def enroler_voix(
        self,
        demandeur: Profil,
        etudiant_id: str,
        audios: list[Fichier],
    ) -> EnrolementOut: ...

    def revoquer_voix(
        self, demandeur: Profil, etudiant_id: str
    ) -> None: ...

    # Reconnaissance faciale : vidéo de la salle.
    def reconnaitre(
        self,
        demandeur: Profil,
        seance_id: str,
        video: Fichier,
    ) -> ReconnaissanceOut: ...

    # Reconnaissance vocale.
    def reconnaitre_voix(
        self,
        demandeur: Profil,
        seance_id: str,
        audios: list[Fichier],
    ) -> ReconnaissanceOut: ...

    # Reconnaissance combinée : vidéo et audios.
    def reconnaitre_combinee(
        self,
        demandeur: Profil,
        seance_id: str,
        video: Fichier,
        audios: list[Fichier],
    ) -> ReconnaissanceOut: ...
