"""Notifications et tableau de bord administrateur (CONTRAT_API.md §3.7)."""

from collections import defaultdict

from ...repositories.depot import Lot
from ...repositories.profils import Profil
from ...schemas.communs import JournalType, ReclamationStatut, Role, SeanceStatut
from ...schemas.divers import DashboardOut, EnrolementGroupeOut, GroupeStatOut, JournalOut, NotificationOut
from ..interfaces import Pagination
from .commun import Contexte, introuvable, paginer
from .referentiel import membres


class NotificationsMetier:
    def __init__(self, ctx: Contexte) -> None:
        self.depot = ctx.depot

    def lister(self, demandeur: Profil, *, non_lues: bool, pagination: Pagination) -> list[NotificationOut]:
        filtres = {"lue": False} if non_lues else {}
        res = sorted(self.depot.lister("notifications", utilisateur_id=demandeur.id, **filtres),
                     key=lambda p: p[1]["cree_le"], reverse=True)
        return [NotificationOut(id=id, type=n["type"], titre=n["titre"], message=n["message"],
                                date=n["cree_le"], lue=bool(n.get("lue")))
                for id, n in paginer(res, pagination)]

    def lire(self, demandeur: Profil, id: str) -> None:
        n = self.depot.lire("notifications", id, champs=["utilisateur_id", "lue"])
        # La notification d'un autre utilisateur est « introuvable » (pas de fuite).
        if n is None or n.get("utilisateur_id") != demandeur.id:
            raise introuvable("Notification")
        if not n.get("lue"):
            lot = Lot()
            lot.maj("notifications", id, {"lue": True})
            self.depot.appliquer(lot)

    def lire_tout(self, demandeur: Profil) -> None:
        lot = Lot()
        for id, _ in self.depot.lister("notifications", champs=[], utilisateur_id=demandeur.id, lue=False):
            lot.maj("notifications", id, {"lue": True})
        # Un batch Firestore est limité à 500 écritures.
        for i in range(0, len(lot.operations), 450):
            self.depot.appliquer(Lot(lot.operations[i:i + 450]))


def _journal(j: dict) -> JournalOut:
    return JournalOut(type=j["type"], texte=j.get("texte", ""), date=j["cree_le"])


class AdminMetier:
    def __init__(self, ctx: Contexte) -> None:
        self.ctx = ctx
        self.depot = ctx.depot

    def journaux(self, demandeur: Profil, *, type: JournalType | None, pagination: Pagination) -> list[JournalOut]:
        filtres = {"type": type.value} if type is not None else {}
        res = sorted(self.depot.lister("journaux", **filtres), key=lambda p: p[1]["cree_le"], reverse=True)
        return [_journal(j) for _, j in paginer(res, pagination)]

    def dashboard(self, demandeur: Profil) -> DashboardOut:
        """Taux de présence = présents / effectif des séances validées.
        Sans séance validée : 1 pour un groupe et le taux global, 0 pour un
        jour de la semaine (pas de barre)."""
        ctx = self.ctx
        utilisateurs = dict(self.depot.lister("utilisateurs", actif=True))
        nb = defaultdict(int)
        for u in utilisateurs.values():
            nb[u.get("role")] += 1

        seances = self.depot.lister("seances")
        validees = [s for _, s in seances if s.get("statut") == SeanceStatut.validee.value]

        def taux(liste: list[dict], defaut: float) -> float:
            effectif = sum(s.get("effectif", 0) for s in liste)
            return defaut if effectif == 0 else round(sum(s.get("presents") or 0 for s in liste) / effectif, 4)

        semaine = ctx.semaine()
        par_jour = defaultdict(list)
        for s in validees:
            par_jour[ctx.jour(s["debut"])].append(s)
        lundi = semaine[0]
        seances_semaine = sum(1 for _, s in seances if 0 <= (ctx.jour(s["debut"]) - lundi).days < 7)

        par_groupe = defaultdict(list)
        for s in validees:
            par_groupe[s["groupe_id"]].append(s)
        filieres = dict(self.depot.lister("filieres"))
        groupes_out, enrolement = [], []
        for gid, g in sorted(self.depot.lister("groupes"), key=lambda p: p[1].get("code", "")):
            inscrits = membres(ctx, gid)
            groupes_out.append(GroupeStatOut(
                libelle=g["libelle"], filiere=(filieres.get(g.get("filiere_id")) or {}).get("libelle", ""),
                effectif=len(inscrits), taux=taux(par_groupe.get(gid, []), 1.0)))
            enrolement.append(EnrolementGroupeOut(
                groupe_id=gid, groupe=g["libelle"], total=len(inscrits),
                enroles=sum(1 for _, e in inscrits if e.get("enrole_visage"))))

        en_attente = len(self.depot.lister("reclamations", champs=[], statut=ReclamationStatut.en_attente.value))
        journal = sorted((j for _, j in self.depot.lister("journaux")), key=lambda j: j["cree_le"], reverse=True)
        return DashboardOut(
            taux_global=taux(validees, 1.0),
            taux_semaine=[taux(par_jour.get(j, []), 0.0) for j in semaine],
            etudiants=nb[Role.etudiant.value], professeurs=nb[Role.professeur.value],
            seances_semaine=seances_semaine, reclamations_en_attente=en_attente,
            groupes=groupes_out, enrolement=enrolement, journal=[_journal(j) for j in journal[:10]],
        )
