"""Filières, groupes, modules et affectations (CONTRAT_API.md §3.3)."""

from ...repositories.depot import DocumentExistant, Lot
from ...repositories.profils import Profil
from ...schemas.communs import Role
from ...schemas.referentiel import (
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
from ..interfaces import Pagination
from .commun import (
    CHAMPS_ETUDIANT,
    Contexte,
    conflit,
    introuvable,
    invalide,
    journaliser,
    nom_professeur,
    paginer,
    refuse,
    slug,
)


def membres(ctx: Contexte, groupe_id: str) -> list[tuple[str, dict]]:
    """Étudiants actifs d'un groupe (`(uid, etudiants/{uid})`), triés par nom."""
    etudiants = ctx.depot.lister("etudiants", champs=CHAMPS_ETUDIANT, groupe_id=groupe_id)
    actifs = {uid: u for uid, u in ctx.depot.lister("utilisateurs", role="etudiant") if u.get("actif")}
    res = [(uid, e) for uid, e in etudiants if uid in actifs]
    return sorted(res, key=lambda p: (actifs[p[0]].get("nom", ""), actifs[p[0]].get("prenom", "")))


def groupes_du_professeur(ctx: Contexte, professeur_id: str) -> set[str]:
    return {a["groupe_id"] for _, a in ctx.depot.lister("affectations", professeur_id=professeur_id)}


class ReferentielMetier:
    def __init__(self, ctx: Contexte) -> None:
        self.ctx = ctx
        self.depot = ctx.depot

    # ------------------------------------------------------------- Filières

    def _filiere(self, id: str) -> dict:
        f = self.depot.lire("filieres", id)
        if f is None:
            raise introuvable("Filière")
        return f

    def filieres(self, demandeur: Profil, pagination: Pagination) -> list[FiliereOut]:
        res = [FiliereOut(id=id, code=f["code"], libelle=f["libelle"])
               for id, f in self.depot.lister("filieres")]
        return paginer(sorted(res, key=lambda f: f.code), pagination)

    def creer_filiere(self, demandeur: Profil, donnees: FiliereCreate) -> FiliereOut:
        code = donnees.code.upper()
        id = slug(code)
        lot = Lot()
        lot.creer("filieres", id, {"code": code, "libelle": donnees.libelle, "cree_le": self.ctx.maintenant()})
        journaliser(self.ctx, lot, demandeur, "compte", "referentiel.filiere.cree",
                    f"Filière {code} créée", {"filiere_id": id})
        self._appliquer_creation(lot, "Ce code de filière existe déjà.")
        return FiliereOut(id=id, code=code, libelle=donnees.libelle)

    def modifier_filiere(self, demandeur: Profil, id: str, donnees: FiliereUpdate) -> FiliereOut:
        f = self._filiere(id)
        champs = donnees.model_dump(exclude_unset=True, exclude_none=True)
        self._maj(demandeur, "filieres", id, champs, f"Filière {f['code']} modifiée",
                  "referentiel.filiere.modifiee")
        f.update(champs)
        return FiliereOut(id=id, code=f["code"], libelle=f["libelle"])

    def supprimer_filiere(self, demandeur: Profil, id: str) -> None:
        f = self._filiere(id)
        if self.depot.lister("groupes", champs=[], filiere_id=id) or \
                self.depot.lister("modules", champs=[], filiere_id=id):
            raise conflit("ressource_referencee", "Cette filière a encore des groupes ou des modules.")
        self._supprimer(demandeur, "filieres", id, f"Filière {f['code']} supprimée",
                        "referentiel.filiere.supprimee")

    # -------------------------------------------------------------- Groupes

    def _groupe(self, id: str) -> dict:
        g = self.depot.lire("groupes", id)
        if g is None:
            raise introuvable("Groupe")
        return g

    def _groupe_out(self, id: str, g: dict, filieres: dict[str, dict] | None = None) -> GroupeOut:
        f = (filieres or {}).get(g["filiere_id"]) if filieres is not None \
            else self.depot.lire("filieres", g["filiere_id"])
        return GroupeOut(id=id, code=g["code"], libelle=g["libelle"], filiere_id=g["filiere_id"],
                         filiere=(f or {}).get("libelle", ""),
                         annee_universitaire=g.get("annee_universitaire", ""),
                         effectif=len(membres(self.ctx, id)))

    def groupes(self, demandeur: Profil, *, filiere_id: str | None, pagination: Pagination) -> list[GroupeOut]:
        filtres = {"filiere_id": filiere_id} if filiere_id else {}
        filieres = dict(self.depot.lister("filieres"))
        res = [self._groupe_out(id, g, filieres) for id, g in self.depot.lister("groupes", **filtres)]
        return paginer(sorted(res, key=lambda g: g.code), pagination)

    def creer_groupe(self, demandeur: Profil, donnees: GroupeCreate) -> GroupeOut:
        if self.depot.lire("filieres", donnees.filiere_id) is None:
            raise invalide("Filière inconnue.")
        code = donnees.code.upper()
        id = slug(code)
        doc = {"code": code, "libelle": donnees.libelle, "filiere_id": donnees.filiere_id,
               "annee_universitaire": donnees.annee_universitaire, "cree_le": self.ctx.maintenant()}
        lot = Lot()
        lot.creer("groupes", id, doc)
        journaliser(self.ctx, lot, demandeur, "compte", "referentiel.groupe.cree",
                    f"Groupe {code} créé", {"groupe_id": id})
        self._appliquer_creation(lot, "Ce code de groupe existe déjà.")
        return self._groupe_out(id, doc)

    def modifier_groupe(self, demandeur: Profil, id: str, donnees: GroupeUpdate) -> GroupeOut:
        g = self._groupe(id)
        champs = donnees.model_dump(exclude_unset=True, exclude_none=True)
        if "filiere_id" in champs and self.depot.lire("filieres", champs["filiere_id"]) is None:
            raise invalide("Filière inconnue.")
        self._maj(demandeur, "groupes", id, champs, f"Groupe {g['code']} modifié",
                  "referentiel.groupe.modifie")
        g.update(champs)
        return self._groupe_out(id, g)

    def supprimer_groupe(self, demandeur: Profil, id: str) -> None:
        g = self._groupe(id)
        if any(self.depot.lister(col, champs=[], groupe_id=id)
               for col in ("etudiants", "affectations", "seances")):
            raise conflit("ressource_referencee",
                          "Ce groupe a encore des étudiants, des affectations ou des séances.")
        self._supprimer(demandeur, "groupes", id, f"Groupe {g['code']} supprimé",
                        "referentiel.groupe.supprime")

    # -------------------------------------------------------------- Modules

    def _module(self, id: str) -> dict:
        m = self.depot.lire("modules", id)
        if m is None:
            raise introuvable("Module")
        return m

    def _module_out(self, id: str, m: dict, filieres: dict[str, dict] | None = None) -> ModuleOut:
        f = (filieres or {}).get(m["filiere_id"]) if filieres is not None \
            else self.depot.lire("filieres", m["filiere_id"])
        return ModuleOut(id=id, code=m["code"], libelle=m["libelle"], filiere_id=m["filiere_id"],
                         filiere=(f or {}).get("libelle", ""), heures=m.get("heures", 0))

    def modules(self, demandeur: Profil, *, filiere_id: str | None, pagination: Pagination) -> list[ModuleOut]:
        filtres = {"filiere_id": filiere_id} if filiere_id else {}
        filieres = dict(self.depot.lister("filieres"))
        res = [self._module_out(id, m, filieres) for id, m in self.depot.lister("modules", **filtres)]
        return paginer(sorted(res, key=lambda m: m.code), pagination)

    def creer_module(self, demandeur: Profil, donnees: ModuleCreate) -> ModuleOut:
        if self.depot.lire("filieres", donnees.filiere_id) is None:
            raise invalide("Filière inconnue.")
        code = donnees.code.upper()
        id = slug(code)
        doc = {"code": code, "libelle": donnees.libelle, "filiere_id": donnees.filiere_id,
               "heures": donnees.heures, "cree_le": self.ctx.maintenant()}
        lot = Lot()
        lot.creer("modules", id, doc)
        journaliser(self.ctx, lot, demandeur, "compte", "referentiel.module.cree",
                    f"Module {code} · {donnees.libelle} créé", {"module_id": id})
        self._appliquer_creation(lot, "Ce code de module existe déjà.")
        return self._module_out(id, doc)

    def modifier_module(self, demandeur: Profil, id: str, donnees: ModuleUpdate) -> ModuleOut:
        m = self._module(id)
        champs = donnees.model_dump(exclude_unset=True, exclude_none=True)
        if "filiere_id" in champs and self.depot.lire("filieres", champs["filiere_id"]) is None:
            raise invalide("Filière inconnue.")
        self._maj(demandeur, "modules", id, champs, f"Module {m['code']} modifié",
                  "referentiel.module.modifie")
        m.update(champs)
        return self._module_out(id, m)

    def supprimer_module(self, demandeur: Profil, id: str) -> None:
        m = self._module(id)
        if any(self.depot.lister(col, champs=[], module_id=id) for col in ("affectations", "seances")):
            raise conflit("ressource_referencee", "Ce module a encore des affectations ou des séances.")
        self._supprimer(demandeur, "modules", id, f"Module {m['code']} supprimé",
                        "referentiel.module.supprime")

    # ---------------------------------------------------------- Affectations

    def _affectation_out(self, id: str, a: dict, cache: dict[tuple[str, str], dict | None]) -> AffectationOut:
        def lire(col: str, cle: str) -> dict:
            if (col, cle) not in cache:
                cache[(col, cle)] = self.depot.lire(col, cle)
            return cache[(col, cle)] or {}

        return AffectationOut(
            id=id, professeur_id=a["professeur_id"],
            professeur=nom_professeur(lire("utilisateurs", a["professeur_id"])),
            module_id=a["module_id"], module=lire("modules", a["module_id"]).get("libelle", ""),
            groupe_id=a["groupe_id"], groupe=lire("groupes", a["groupe_id"]).get("libelle", ""),
        )

    def affectations(self, demandeur: Profil, *, professeur_id: str | None, groupe_id: str | None,
                     pagination: Pagination) -> list[AffectationOut]:
        if demandeur.role is Role.professeur:
            if professeur_id not in (None, demandeur.id):
                raise refuse("Un professeur ne consulte que ses affectations.")
            professeur_id = demandeur.id
        filtres = {k: v for k, v in (("professeur_id", professeur_id), ("groupe_id", groupe_id)) if v}
        cache: dict = {}
        res = [self._affectation_out(id, a, cache) for id, a in self.depot.lister("affectations", **filtres)]
        return paginer(sorted(res, key=lambda a: (a.professeur, a.module, a.groupe)), pagination)

    def creer_affectation(self, demandeur: Profil, donnees: AffectationCreate) -> AffectationOut:
        prof = self.depot.lire("utilisateurs", donnees.professeur_id)
        if prof is None or prof.get("role") != Role.professeur.value:
            raise invalide("Professeur inconnu.")
        if not prof.get("actif"):
            raise invalide("Ce compte professeur est désactivé.")
        if self.depot.lire("modules", donnees.module_id) is None:
            raise invalide("Module inconnu.")
        if self.depot.lire("groupes", donnees.groupe_id) is None:
            raise invalide("Groupe inconnu.")
        id = f"{donnees.professeur_id}__{donnees.module_id}__{donnees.groupe_id}"
        doc = {**donnees.model_dump(), "cree_le": self.ctx.maintenant()}
        lot = Lot()
        lot.creer("affectations", id, doc)
        journaliser(self.ctx, lot, demandeur, "compte", "referentiel.affectation.creee",
                    f"Affectation {nom_professeur(prof)} · {donnees.module_id} · {donnees.groupe_id}",
                    {"affectation_id": id})
        try:
            self.depot.appliquer(lot)
        except DocumentExistant:
            raise conflit("affectation_existante", "Cette affectation existe déjà.")
        return self._affectation_out(id, doc, {})

    def supprimer_affectation(self, demandeur: Profil, id: str) -> None:
        a = self.depot.lire("affectations", id)
        if a is None:
            raise introuvable("Affectation")
        seances = self.depot.lister("seances", champs=["module_id", "groupe_id"],
                                    professeur_id=a["professeur_id"])
        if any(s.get("module_id") == a["module_id"] and s.get("groupe_id") == a["groupe_id"]
               for _, s in seances):
            raise conflit("ressource_referencee", "Des séances existent pour cette affectation.")
        self._supprimer(demandeur, "affectations", id, f"Affectation {id} supprimée",
                        "referentiel.affectation.supprimee")

    # -------------------------------------------------------------- Communs

    def _appliquer_creation(self, lot: Lot, message: str) -> None:
        try:
            self.depot.appliquer(lot)
        except DocumentExistant:
            raise conflit("code_existant", message)

    def _maj(self, demandeur: Profil, col: str, id: str, champs: dict, texte: str, action: str) -> None:
        if not champs:
            return
        lot = Lot()
        lot.maj(col, id, champs)
        journaliser(self.ctx, lot, demandeur, "compte", action, texte, {"id": id})
        self.depot.appliquer(lot)

    def _supprimer(self, demandeur: Profil, col: str, id: str, texte: str, action: str) -> None:
        lot = Lot()
        lot.supprimer(col, id)
        journaliser(self.ctx, lot, demandeur, "compte", action, texte, {"id": id})
        self.depot.appliquer(lot)
