"""Seuils et réglages (`parametres/application`, CONTRAT_FIRESTORE §2.14)."""

from ...repositories.depot import Lot
from ...repositories.profils import Profil
from ...schemas.divers import Parametres
from .commun import Contexte, journaliser

CHAMPS = tuple(Parametres.model_fields)


class ParametresMetier:
    def __init__(self, ctx: Contexte) -> None:
        self.ctx = ctx

    def valeurs(self) -> Parametres:
        """Document en base, sinon valeurs par défaut (configuration)."""
        doc = self.ctx.depot.lire("parametres", "application", champs=CHAMPS)
        return Parametres(**{**self.ctx.parametres_defaut, **(doc or {})})

    def seuil_absences(self) -> int:
        return self.valeurs().seuil_absences

    def lire(self, demandeur: Profil) -> Parametres:
        return self.valeurs()

    def enregistrer(self, demandeur: Profil, parametres: Parametres) -> Parametres:
        lot = Lot()
        lot.ecrire("parametres", "application", {**parametres.model_dump(),
                                                 "maj_le": self.ctx.maintenant(), "maj_par": demandeur.id})
        journaliser(self.ctx, lot, demandeur, "compte", "parametres.maj", "Paramètres de reconnaissance modifiés")
        self.ctx.depot.appliquer(lot)
        return parametres
