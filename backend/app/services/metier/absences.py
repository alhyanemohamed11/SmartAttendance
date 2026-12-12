"""Absences et accueil étudiant (CONTRAT_API.md §3.5, §4.6).

Une absence `justifiee` (réclamation acceptée) ne compte plus dans
l'assiduité, la série ni les statistiques par module.
"""

from collections import defaultdict

from ...repositories.profils import Profil
from ...schemas.absences import AbsenceOut, AccueilEtudiantOut, EtudiantResume, StatModuleOut
from ...schemas.communs import AbsenceStatut, JourEtat, Role, SeanceStatut
from ..interfaces import Pagination
from .commun import CHAMPS_ETUDIANT, Contexte, introuvable, paginer, refuse
from .seances import seance_out


def compte(a: dict) -> bool:
    """L'absence pèse-t-elle sur l'assiduité ?"""
    return a.get("statut") != AbsenceStatut.justifiee.value


class AbsencesMetier:
    def __init__(self, ctx: Contexte, seuil_absences) -> None:
        self.ctx = ctx
        self.depot = ctx.depot
        self._seuil_absences = seuil_absences

    def _out(self, id: str, a: dict, cache: dict) -> AbsenceOut:
        uid = a["etudiant_id"]
        if uid not in cache:
            u = self.depot.lire("utilisateurs", uid) or {}
            e = self.depot.lire("etudiants", uid, champs=CHAMPS_ETUDIANT) or {}
            cache[uid] = EtudiantResume(id=uid, prenom=u.get("prenom", ""), nom=u.get("nom", ""),
                                        matricule=e.get("matricule", ""))
        reclamation = self.depot.lire("reclamations", id, champs=["statut"])
        return AbsenceOut(
            id=id, seance_id=a["seance_id"], module=a.get("module_libelle", ""),
            professeur=a.get("professeur_nom", ""), salle=a.get("salle", ""), debut=a["debut"], fin=a["fin"],
            mode=a.get("mode"), statut=a["statut"], score=a.get("score"),
            reclamation_id=id if reclamation is not None else None,
            # Retiré par la route pour un étudiant.
            etudiant=cache[uid],
        )

    def _peut_voir(self, demandeur: Profil, a: dict) -> None:
        if demandeur.role is Role.etudiant and a["etudiant_id"] != demandeur.id:
            raise refuse("Cette absence n'est pas la vôtre.")
        if demandeur.role is Role.professeur and a["professeur_id"] != demandeur.id:
            raise refuse("Cette absence ne concerne pas vos séances.")

    def lister(self, demandeur: Profil, *, seance_id: str | None, etudiant_id: str | None,
               statut: AbsenceStatut | None, pagination: Pagination) -> list[AbsenceOut]:
        filtres: dict = {}
        if demandeur.role is Role.etudiant:
            if etudiant_id not in (None, demandeur.id):
                raise refuse("Un étudiant ne consulte que ses absences.")
            etudiant_id = demandeur.id
        elif demandeur.role is Role.professeur:
            filtres["professeur_id"] = demandeur.id
        if seance_id:
            filtres["seance_id"] = seance_id
        if etudiant_id:
            filtres["etudiant_id"] = etudiant_id
        if statut is not None:
            filtres["statut"] = statut.value
        res = sorted(self.depot.lister("absences", **filtres), key=lambda p: p[1]["debut"], reverse=True)
        cache: dict = {}
        return [self._out(id, a, cache) for id, a in paginer(res, pagination)]

    def detail(self, demandeur: Profil, id: str) -> AbsenceOut:
        a = self.depot.lire("absences", id)
        if a is None:
            raise introuvable("Absence")
        self._peut_voir(demandeur, a)
        return self._out(id, a, {})

    def accueil(self, demandeur: Profil) -> AccueilEtudiantOut:
        ctx = self.ctx
        maintenant = ctx.maintenant()
        groupe_id = demandeur.groupe_id
        seances = ctx.depot.lister("seances", groupe_id=groupe_id) if groupe_id else []
        validees = sorted(((id, s) for id, s in seances if s.get("statut") == SeanceStatut.validee.value),
                          key=lambda p: p[1]["debut"], reverse=True)
        absences = {a["seance_id"]: a for _, a in ctx.depot.lister("absences", etudiant_id=demandeur.id)
                    if compte(a)}

        nb_seances = len(validees)
        nb_absences = sum(1 for id, _ in validees if id in absences)
        assiduite = 1.0 if nb_seances == 0 else round(1 - nb_absences / nb_seances, 4)

        serie = 0
        for id, _ in validees:
            if id in absences:
                break
            serie += 1

        aujourdhui = ctx.jour(maintenant)
        par_jour: dict = defaultdict(list)
        for id, s in seances:
            par_jour[ctx.jour(s["debut"])].append((id, s))
        semaine = []
        for j in ctx.semaine():
            du_jour = par_jour.get(j, [])
            if j == aujourdhui:
                etat = JourEtat.aujourdhui
            elif j > aujourdhui:
                etat = JourEtat.a_venir if du_jour else JourEtat.libre
            elif any(id in absences for id, _ in du_jour):
                etat = JourEtat.absent
            elif any(s.get("statut") == SeanceStatut.validee.value for _, s in du_jour):
                etat = JourEtat.present
            else:
                etat = JourEtat.libre
            semaine.append(etat)

        a_venir = sorted(((id, s) for id, s in seances
                          if s.get("statut") != SeanceStatut.validee.value and s["fin"] > maintenant),
                         key=lambda p: p[1]["debut"])
        prochaine = seance_out(*a_venir[0]) if a_venir else None

        seuil = self._seuil_absences()
        stats: dict[str, dict] = {}
        for id, s in validees:
            st = stats.setdefault(s["module_id"], {"module": s.get("module_libelle", ""), "absences": 0,
                                                   "seances": 0})
            st["seances"] += 1
            st["absences"] += id in absences
        stats_modules = sorted(
            (StatModuleOut(module_id=m, seuil=seuil, **v) for m, v in stats.items()),
            key=lambda m: m.module,
        )
        non_lues = len(ctx.depot.lister("notifications", champs=[], utilisateur_id=demandeur.id, lue=False))
        return AccueilEtudiantOut(
            groupe=demandeur.groupe or "", assiduite=assiduite, absences=nb_absences, seances=nb_seances,
            serie=serie, semaine=semaine, prochaine_seance=prochaine, stats_modules=stats_modules,
            non_lues=non_lues,
        )
