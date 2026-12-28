"""Séances, appel et validation (CONTRAT_API.md §3.4, §4.3 à §4.5)."""

from datetime import date, datetime, timedelta

from ...errors import ApiError
from ...repositories.depot import DocumentExistant, Lot
from ...repositories.profils import Profil
from ...schemas.communs import PresenceStatut, Role, SeanceStatut
from ...schemas.seances import (
    AppelEtudiantOut,
    AppelOut,
    BrouillonIn,
    SeanceCreate,
    SeanceOut,
    SeanceUpdate,
    ValiderOut,
    ValiderRequest,
)
from ..interfaces import Pagination
from .emails_etudiants import message_absence, message_seuil
from .commun import (
    Contexte,
    conflit,
    introuvable,
    invalide,
    journaliser,
    nom_professeur,
    notifier,
    paginer,
    refuse,
)
from .referentiel import membres

DUREE_MAX = timedelta(hours=6)


def etudiant_hors_groupe(uid: str) -> ApiError:
    return ApiError(422, "etudiant_hors_groupe", f"L'étudiant {uid} n'appartient pas au groupe de la séance.")


def appel_incomplet(manquants: int) -> ApiError:
    return ApiError(422, "appel_incomplet",
                    f"L'appel doit contenir tous les étudiants du groupe ({manquants} manquant(s)).")


def seance_out(id: str, s: dict) -> SeanceOut:
    validee = s.get("statut") == SeanceStatut.validee.value
    return SeanceOut(
        id=id, module_id=s["module_id"], module=s.get("module_libelle", ""),
        groupe_id=s["groupe_id"], groupe=s.get("groupe_libelle", ""),
        professeur_id=s["professeur_id"], professeur=s.get("professeur_nom", ""),
        salle=s.get("salle", ""), debut=s["debut"], fin=s["fin"], effectif=s.get("effectif", 0),
        presents=s.get("presents") if validee else None, mode=s.get("mode") if validee else None,
        validee=validee,
    )


class SeancesMetier:
    def __init__(self, ctx: Contexte, seuil_absences) -> None:
        self.ctx = ctx
        self.depot = ctx.depot
        # Fonction qui renvoie le seuil d'absences courant (paramètres).
        self._seuil_absences = seuil_absences

    # ---------------------------------------------------------------- Accès

    def _lire(self, id: str) -> dict:
        s = self.depot.lire("seances", id)
        if s is None:
            raise introuvable("Séance")
        return s

    def _peut_voir(self, demandeur: Profil, s: dict) -> None:
        if demandeur.role is Role.professeur and s["professeur_id"] != demandeur.id:
            raise refuse("Cette séance n'est pas la vôtre.")
        if demandeur.role is Role.etudiant and s["groupe_id"] != demandeur.groupe_id:
            raise refuse("Cette séance ne concerne pas votre groupe.")

    def _proprietaire(self, demandeur: Profil, s: dict) -> None:
        """A (gestion) ou le professeur de la séance."""
        if demandeur.role is Role.admin:
            return
        if demandeur.role is not Role.professeur or s["professeur_id"] != demandeur.id:
            raise refuse("Seul le professeur de la séance peut faire cette action.")

    def _prof_de_la_seance(self, demandeur: Profil, s: dict) -> None:
        if s["professeur_id"] != demandeur.id:
            raise refuse("Seul le professeur de la séance peut faire l'appel.")

    @staticmethod
    def _modifiable(s: dict) -> None:
        if s.get("statut") == SeanceStatut.validee.value:
            raise conflit("seance_deja_validee", "L'appel de cette séance est déjà validé.")

    # --------------------------------------------------------------- Lecture

    def lister(self, demandeur: Profil, *, date: date | None, du: date | None, au: date | None,
               statut: SeanceStatut | None, professeur_id: str | None, groupe_id: str | None,
               pagination: Pagination) -> list[SeanceOut]:
        if demandeur.role is Role.professeur:
            if professeur_id not in (None, demandeur.id):
                raise refuse("Un professeur ne consulte que ses séances.")
            professeur_id = demandeur.id
        elif demandeur.role is Role.etudiant:
            if groupe_id not in (None, demandeur.groupe_id):
                raise refuse("Un étudiant ne consulte que les séances de son groupe.")
            if not demandeur.groupe_id:
                return []
            groupe_id = demandeur.groupe_id

        filtres = {k: v for k, v in (("professeur_id", professeur_id), ("groupe_id", groupe_id)) if v}
        if statut is not None:
            filtres["statut"] = statut.value
        debut = fin = None
        if date is not None:
            debut, fin = self.ctx.bornes_jour(date)
        else:
            if du is not None:
                debut = self.ctx.bornes_jour(du)[0]
            if au is not None:
                fin = self.ctx.bornes_jour(au)[1]
            if debut and fin and fin <= debut:
                raise invalide("au doit être postérieur ou égal à du.")
        res = [
            (id, s) for id, s in self.depot.lister("seances", **filtres)
            if (debut is None or s["debut"] >= debut) and (fin is None or s["debut"] < fin)
        ]
        # Historique (`statut=validee`) : les plus récentes d'abord.
        recent_d_abord = statut is SeanceStatut.validee
        res.sort(key=lambda p: p[1]["debut"], reverse=recent_d_abord)
        return paginer([seance_out(id, s) for id, s in res], pagination)

    def detail(self, demandeur: Profil, id: str) -> SeanceOut:
        s = self._lire(id)
        self._peut_voir(demandeur, s)
        return seance_out(id, s)

    # ------------------------------------------------------------- Écriture

    def _verifier_horaire(self, debut: datetime, fin: datetime, professeur_id: str, groupe_id: str,
                          sauf: str | None = None) -> None:
        if fin <= debut:
            raise invalide("fin doit être postérieure à debut.")
        if fin - debut > DUREE_MAX:
            raise invalide("Une séance dure au plus 6 heures.")
        if self.ctx.jour(debut) != self.ctx.jour(fin - timedelta(microseconds=1)):
            raise invalide("Une séance commence et finit le même jour.")
        for champ, valeur in (("professeur_id", professeur_id), ("groupe_id", groupe_id)):
            for id, s in self.depot.lister("seances", champs=["debut", "fin"], **{champ: valeur}):
                if id != sauf and s["debut"] < fin and debut < s["fin"]:
                    qui = "Le professeur" if champ == "professeur_id" else "Le groupe"
                    raise conflit("conflit_horaire", f"{qui} a déjà une séance sur ce créneau.")

    def creer(self, demandeur: Profil, donnees: SeanceCreate) -> SeanceOut:
        if demandeur.role is Role.professeur:
            professeur_id = demandeur.id
        else:
            if not donnees.professeur_id:
                raise invalide("professeur_id est obligatoire pour un administrateur.")
            professeur_id = donnees.professeur_id
        with self.depot.verrou():
            aff = f"{professeur_id}__{donnees.module_id}__{donnees.groupe_id}"
            if self.depot.lire("affectations", aff) is None:
                raise conflit("affectation_inexistante",
                              "Ce professeur n'est pas affecté à ce module pour ce groupe.")
            prof = self.depot.lire("utilisateurs", professeur_id) or {}
            module = self.depot.lire("modules", donnees.module_id) or {}
            groupe = self.depot.lire("groupes", donnees.groupe_id) or {}
            self._verifier_horaire(donnees.debut, donnees.fin, professeur_id, donnees.groupe_id)
            id = self.depot.nouvel_id("seances")
            doc = {
                "module_id": donnees.module_id, "groupe_id": donnees.groupe_id,
                "professeur_id": professeur_id, "module_libelle": module.get("libelle", ""),
                "groupe_libelle": groupe.get("libelle", ""), "professeur_nom": nom_professeur(prof),
                "salle": donnees.salle, "debut": donnees.debut, "fin": donnees.fin,
                "effectif": len(membres(self.ctx, donnees.groupe_id)), "statut": SeanceStatut.planifiee.value,
                "mode": None, "presents": None, "brouillon": None, "validee_le": None, "validee_par": None,
                "cree_le": self.ctx.maintenant(), "cree_par": demandeur.id,
            }
            lot = Lot()
            lot.creer("seances", id, doc)
            self.depot.appliquer(lot)
        return seance_out(id, doc)

    def modifier(self, demandeur: Profil, id: str, donnees: SeanceUpdate) -> SeanceOut:
        champs = donnees.model_dump(exclude_unset=True, exclude_none=True)
        with self.depot.verrou():
            s = self._lire(id)
            self._proprietaire(demandeur, s)
            self._modifiable(s)
            if not champs:
                return seance_out(id, s)
            if "debut" in champs or "fin" in champs:
                debut, fin = champs.get("debut", s["debut"]), champs.get("fin", s["fin"])
                self._verifier_horaire(debut, fin, s["professeur_id"], s["groupe_id"], sauf=id)
            lot = Lot()
            lot.maj("seances", id, champs)
            self.depot.appliquer(lot)
        s.update(champs)
        return seance_out(id, s)

    def supprimer(self, demandeur: Profil, id: str, *, confirmer_validee: bool = False) -> None:
        if confirmer_validee and demandeur.role is not Role.admin:
            raise refuse("Seul un administrateur peut supprimer une séance validée.")

        def supprimer_dans(depot):
            s = depot.lire("seances", id)
            if s is None:
                raise introuvable("Séance")
            self._proprietaire(demandeur, s)
            if not confirmer_validee:
                self._modifiable(s)
            elif s["statut"] != SeanceStatut.validee.value:
                raise conflit("statut_modifie", "Le statut a changé. Actualisez les séances.")

            lot = Lot()
            if confirmer_validee:
                if depot.lister("reclamations", champs=[], seance_id=id):
                    raise conflit("ressource_referencee", "Une réclamation est liée à cette séance.")
                absences = depot.lister("absences", champs=[], seance_id=id)
                notifications = depot.lister("notifications", champs=[], **{"ref.seance_id": id})
                if len(absences) + len(notifications) > 498:
                    raise conflit("lot_trop_grand", "Trop de données liées pour une seule suppression.")
                for aid, _ in absences:
                    lot.supprimer("absences", aid)
                for nid, _ in notifications:
                    lot.supprimer("notifications", nid)
                journaliser(self.ctx, lot, demandeur, "validation", "seance.validee.supprimee",
                            f"Séance validée supprimée · {s.get('module_libelle', '')}",
                            {"seance_id": id, "absences": len(absences), "notifications": len(notifications)})
            lot.supprimer("seances", id)
            depot.appliquer(lot)

        self.depot.atomique(supprimer_dans)

    # ------------------------------------------------------------------ Appel

    def _appel_out(self, id: str, s: dict) -> AppelOut:
        brouillon = s.get("brouillon") or {}
        utilisateurs = dict(self.depot.lister("utilisateurs", role=Role.etudiant.value))
        voix = {v for v, _ in self.depot.lister("empreintes_voix", champs=[])}
        etudiants = []
        for uid, e in membres(self.ctx, s["groupe_id"]):
            u = utilisateurs.get(uid, {})
            etudiants.append(AppelEtudiantOut(
                id=uid, prenom=u.get("prenom", ""), nom=u.get("nom", ""), matricule=e.get("matricule", ""),
                avatar_index=int(u.get("avatar_index", 0) or 0), enrole_visage=bool(e.get("enrole_visage")),
                enrole_voix=uid in voix, statut=brouillon.get(uid, PresenceStatut.absent.value),
            ))
        return AppelOut(seance=seance_out(id, s), mode=s.get("mode"), etudiants=etudiants)

    def appel(self, demandeur: Profil, id: str) -> AppelOut:
        s = self._lire(id)
        self._prof_de_la_seance(demandeur, s)
        return self._appel_out(id, s)

    def enregistrer_brouillon(self, demandeur: Profil, id: str, brouillon: BrouillonIn) -> AppelOut:
        with self.depot.verrou():
            s = self._lire(id)
            self._prof_de_la_seance(demandeur, s)
            self._modifiable(s)
            inscrits = {uid for uid, _ in membres(self.ctx, s["groupe_id"])}
            for st in brouillon.statuts:
                if st.etudiant_id not in inscrits:
                    raise etudiant_hors_groupe(st.etudiant_id)
            # Fusion : une proposition partielle (IA) n'efface pas le reste.
            fusion = {**(s.get("brouillon") or {}),
                      **{st.etudiant_id: st.statut.value for st in brouillon.statuts}}
            maj = {"brouillon": fusion, "mode": brouillon.mode.value}
            lot = Lot()
            lot.maj("seances", id, maj)
            self.depot.appliquer(lot)
        s.update(maj)
        return self._appel_out(id, s)

    def valider(self, demandeur: Profil, requete: ValiderRequest) -> ValiderOut:
        id = requete.seance_id
        with self.depot.verrou():
            s = self._lire(id)
            self._prof_de_la_seance(demandeur, s)
            self._modifiable(s)

            inscrits = {uid for uid, _ in membres(self.ctx, s["groupe_id"])}
            vus: set[str] = set()
            for st in requete.statuts:
                if st.etudiant_id in vus:
                    raise invalide(f"L'étudiant {st.etudiant_id} apparaît deux fois.")
                vus.add(st.etudiant_id)
                if st.etudiant_id not in inscrits:
                    raise etudiant_hors_groupe(st.etudiant_id)
            if vus != inscrits:
                raise appel_incomplet(len(inscrits - vus))

            maintenant = self.ctx.maintenant()
            absents = [st for st in requete.statuts if st.statut is PresenceStatut.absent]
            presents = len(requete.statuts) - len(absents)
            seuil = self._seuil_absences()
            lot = Lot()
            notifications = 0
            # Emails préparés ici, envoyés seulement après l'écriture réussie.
            emails = []
            profils = (dict(self.depot.lister("utilisateurs", role="etudiant"))
                       if self.ctx.emails.actif and absents else {})
            for st in absents:
                aid = f"{id}__{st.etudiant_id}"
                lot.creer("absences", aid, {
                    "seance_id": id, "etudiant_id": st.etudiant_id, "module_id": s["module_id"],
                    "groupe_id": s["groupe_id"], "professeur_id": s["professeur_id"],
                    "module_libelle": s.get("module_libelle", ""), "professeur_nom": s.get("professeur_nom", ""),
                    "salle": s.get("salle", ""), "debut": s["debut"], "fin": s["fin"],
                    "mode": requete.mode.value, "statut": "non_justifiee", "score": st.score,
                    "valide_par": demandeur.id, "cree_le": maintenant, "maj_le": maintenant,
                })
                notifier(self.ctx, lot, st.etudiant_id, "absence", "Absence enregistrée",
                         f"{s.get('module_libelle', '')} · validée par {s.get('professeur_nom', '')}",
                         {"absence_id": aid, "seance_id": id})
                notifications += 1
                if st.etudiant_id in profils:
                    emails.append(message_absence(self.ctx, st.etudiant_id, profils[st.etudiant_id], s))
                # Rappel quand l'étudiant atteint le seuil d'absences du module.
                deja = sum(1 for _, a in self.depot.lister("absences", champs=["module_id", "statut"],
                                                           etudiant_id=st.etudiant_id)
                           if a.get("module_id") == s["module_id"] and a.get("statut") != "justifiee")
                if deja + 1 == seuil:
                    notifier(self.ctx, lot, st.etudiant_id, "rappel", "Seuil d'absences atteint",
                             f"{s.get('module_libelle', '')} · {seuil} absences", {"seance_id": id})
                    notifications += 1
                    if st.etudiant_id in profils:
                        emails.append(message_seuil(self.ctx, st.etudiant_id, profils[st.etudiant_id], s, seuil))
            maj = {
                "statut": SeanceStatut.validee.value, "mode": requete.mode.value, "presents": presents,
                "effectif": len(inscrits),
                "brouillon": {st.etudiant_id: st.statut.value for st in requete.statuts},
                "validee_le": maintenant, "validee_par": demandeur.id,
            }
            lot.maj("seances", id, maj)
            journaliser(self.ctx, lot, demandeur, "validation", "appel.valide",
                        f"Pr. {demandeur.nom} a validé l'appel · {s.get('module_libelle', '')}",
                        {"seance_id": id, "absents": len(absents)})
            try:
                self.depot.appliquer(lot)
            except DocumentExistant:
                raise conflit("seance_deja_validee", "L'appel de cette séance est déjà validé.")
        s.update(maj)
        # Appel enregistré : les emails partent en arrière-plan (un échec n'annule rien).
        self.ctx.emails.envoyer([m for m in emails if m is not None])
        return ValiderOut(seance=seance_out(id, s), presents=presents, absents=len(absents),
                          absences_creees=len(absents), notifications_envoyees=notifications)
