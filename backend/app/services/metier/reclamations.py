"""Réclamations (CONTRAT_API.md §3.6, §4.7). `id` = `absence_id`."""

from ...repositories.depot import DocumentExistant, Lot
from ...repositories.profils import Profil
from ...schemas.communs import AbsenceStatut, Decision, ReclamationStatut, Role
from ...schemas.reclamations import EtudiantReclamation, ReclamationCreate, ReclamationOut, TraiterRequest
from ..interfaces import Pagination
from .commun import CHAMPS_ETUDIANT, Contexte, conflit, introuvable, invalide, journaliser, nom_court, notifier, paginer, refuse


class ReclamationsMetier:
    def __init__(self, ctx: Contexte) -> None:
        self.ctx = ctx
        self.depot = ctx.depot

    def _etudiant(self, uid: str, cache: dict) -> EtudiantReclamation:
        if uid not in cache:
            u = self.depot.lire("utilisateurs", uid) or {}
            e = self.depot.lire("etudiants", uid, champs=CHAMPS_ETUDIANT) or {}
            g = self.depot.lire("groupes", e["groupe_id"]) if e.get("groupe_id") else None
            cache[uid] = EtudiantReclamation(
                id=uid, prenom=u.get("prenom", ""), nom=u.get("nom", ""), matricule=e.get("matricule", ""),
                groupe=(g or {}).get("libelle", ""), avatar_index=int(u.get("avatar_index", 0) or 0))
        return cache[uid]

    def _out(self, id: str, r: dict, cache: dict) -> ReclamationOut:
        return ReclamationOut(
            id=id, absence_id=r["absence_id"], etudiant=self._etudiant(r["etudiant_id"], cache),
            module=r.get("module_libelle", ""), date_absence=r["date_absence"], motif=r["motif"],
            description=r.get("description", ""), cree_le=r["cree_le"], statut=r["statut"],
            reponse=r.get("reponse"), justificatif=r.get("justificatif_nom"), mode=r.get("mode"),
            distance=r.get("score"),
        )

    def _peut_voir(self, demandeur: Profil, r: dict) -> None:
        if demandeur.role is Role.etudiant and r["etudiant_id"] != demandeur.id:
            raise refuse("Cette réclamation n'est pas la vôtre.")
        if demandeur.role is Role.professeur:
            a = self.depot.lire("absences", r["absence_id"], champs=["professeur_id"]) or {}
            if a.get("professeur_id") != demandeur.id:
                raise refuse("Cette réclamation ne concerne pas vos séances.")

    def _lire(self, id: str) -> dict:
        r = self.depot.lire("reclamations", id)
        if r is None:
            raise introuvable("Réclamation")
        return r

    def deposer(self, demandeur: Profil, donnees: ReclamationCreate) -> ReclamationOut:
        if len(donnees.description.strip()) < 5:
            raise invalide("La description doit contenir au moins 5 caractères.")
        with self.depot.verrou():
            a = self.depot.lire("absences", donnees.absence_id)
            if a is None:
                raise introuvable("Absence")
            if a["etudiant_id"] != demandeur.id:
                raise refuse("Cette absence n'est pas la vôtre.")
            if self.depot.lire("reclamations", donnees.absence_id, champs=[]) is not None:
                raise conflit("reclamation_existante", "Une réclamation existe déjà pour cette absence.")
            if a["statut"] != AbsenceStatut.non_justifiee.value:
                raise conflit("absence_non_reclamable", "Cette absence ne peut plus faire l'objet d'une réclamation.")
            maintenant = self.ctx.maintenant()
            id = donnees.absence_id
            doc = {
                "absence_id": id, "etudiant_id": demandeur.id, "seance_id": a["seance_id"],
                "module_libelle": a.get("module_libelle", ""), "date_absence": a["debut"], "mode": a.get("mode"),
                "score": a.get("score"), "motif": donnees.motif.value, "description": donnees.description.strip(),
                "justificatif_nom": donnees.justificatif_nom, "statut": ReclamationStatut.en_attente.value,
                "reponse": None, "traitee_par": None, "traitee_le": None, "cree_le": maintenant,
            }
            lot = Lot()
            lot.creer("reclamations", id, doc)
            lot.maj("absences", id, {"statut": AbsenceStatut.en_reclamation.value, "maj_le": maintenant})
            for uid, _ in self.depot.lister("utilisateurs", champs=[], role=Role.admin.value, actif=True):
                notifier(self.ctx, lot, uid, "reclamation", "Nouvelle réclamation",
                         f"{demandeur.prenom} {demandeur.nom} · {a.get('module_libelle', '')}",
                         {"reclamation_id": id, "absence_id": id})
            try:
                self.depot.appliquer(lot)
            except DocumentExistant:
                raise conflit("reclamation_existante", "Une réclamation existe déjà pour cette absence.")
        return self._out(id, doc, {})

    def lister(self, demandeur: Profil, *, statut: ReclamationStatut | None,
               pagination: Pagination) -> list[ReclamationOut]:
        filtres: dict = {}
        if statut is not None:
            filtres["statut"] = statut.value
        if demandeur.role is Role.etudiant:
            filtres["etudiant_id"] = demandeur.id
        res = self.depot.lister("reclamations", **filtres)
        if demandeur.role is Role.professeur:
            mes_absences = {id for id, _ in self.depot.lister("absences", champs=[], professeur_id=demandeur.id)}
            res = [(id, r) for id, r in res if r["absence_id"] in mes_absences]
        res.sort(key=lambda p: p[1]["cree_le"], reverse=True)
        cache: dict = {}
        return [self._out(id, r, cache) for id, r in paginer(res, pagination)]

    def detail(self, demandeur: Profil, id: str) -> ReclamationOut:
        r = self._lire(id)
        self._peut_voir(demandeur, r)
        return self._out(id, r, {})

    def traiter(self, demandeur: Profil, id: str, requete: TraiterRequest) -> ReclamationOut:
        with self.depot.verrou():
            r = self._lire(id)
            if r["statut"] != ReclamationStatut.en_attente.value:
                raise conflit("reclamation_deja_traitee", "Cette réclamation a déjà été traitée.")
            acceptee = requete.decision is Decision.acceptee
            maintenant = self.ctx.maintenant()
            maj = {"statut": requete.decision.value, "reponse": requete.reponse, "traitee_par": demandeur.id,
                   "traitee_le": maintenant}
            lot = Lot()
            lot.maj("reclamations", id, maj)
            if self.depot.lire("absences", r["absence_id"], champs=[]) is not None:
                statut = AbsenceStatut.justifiee if acceptee else AbsenceStatut.non_justifiee
                lot.maj("absences", r["absence_id"], {"statut": statut.value, "maj_le": maintenant})
            module = r.get("module_libelle", "")
            notifier(self.ctx, lot, r["etudiant_id"], "reclamation",
                     "Réclamation acceptée" if acceptee else "Réclamation refusée",
                     f"{module} · {requete.reponse}" if requete.reponse else module,
                     {"reclamation_id": id, "absence_id": r["absence_id"]})
            etu = self.depot.lire("utilisateurs", r["etudiant_id"]) or {}
            journaliser(self.ctx, lot, demandeur, "reclamation", "reclamation.traitee",
                        f"{nom_court({'prenom': demandeur.prenom, 'nom': demandeur.nom})} a "
                        f"{'accepté' if acceptee else 'refusé'} la réclamation de {nom_court(etu)} · {module}",
                        {"reclamation_id": id, "decision": requete.decision.value})
            self.depot.appliquer(lot)
        r.update(maj)
        return self._out(id, r, {})
