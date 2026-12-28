"""Comptes utilisateurs et étudiants (CONTRAT_API.md §3.2)."""

import secrets
import string

from ...errors import ApiError
from ...repositories.comptes import EmailExistant
from ...repositories.depot import Lot
from ...repositories.profils import Profil, construire_profil
from ...schemas.communs import Role
from ...schemas.utilisateurs import (
    EtudiantOut,
    UtilisateurCree,
    UtilisateurCreate,
    UtilisateurOut,
    UtilisateurUpdate,
)
from ..interfaces import Pagination
from .commun import (
    CHAMPS_ETUDIANT,
    Contexte,
    conflit,
    correspond,
    introuvable,
    invalide,
    journaliser,
    nom_court,
    paginer,
    refuse,
)
from .referentiel import groupes_du_professeur

_ALPHABET = string.ascii_letters + string.digits


def mot_de_passe_temporaire() -> str:
    """12 caractères aléatoires (au moins une minuscule, une majuscule, un chiffre)."""
    while True:
        mdp = "".join(secrets.choice(_ALPHABET) for _ in range(12))
        if any(c.islower() for c in mdp) and any(c.isupper() for c in mdp) and any(c.isdigit() for c in mdp):
            return mdp


class UtilisateursMetier:
    def __init__(self, ctx: Contexte) -> None:
        self.ctx = ctx
        self.depot = ctx.depot

    # ---------------------------------------------------------------- Lecture

    def _contexte_etudiants(self) -> tuple[dict, dict, set]:
        etudiants = dict(self.depot.lister("etudiants", champs=CHAMPS_ETUDIANT))
        groupes = dict(self.depot.lister("groupes"))
        voix = {id for id, _ in self.depot.lister("empreintes_voix", champs=[])}
        return etudiants, groupes, voix

    def _out(self, uid: str, u: dict, etudiants: dict, groupes: dict, voix: set) -> UtilisateurOut:
        etu = etudiants.get(uid)
        groupe = groupes.get(etu["groupe_id"]) if etu and etu.get("groupe_id") else None
        return construire_profil(uid, u, etu, groupe, uid in voix).to_out()

    def _lire(self, id: str) -> dict:
        u = self.depot.lire("utilisateurs", id)
        if u is None:
            raise introuvable("Utilisateur")
        return u

    def _un(self, id: str) -> UtilisateurOut:
        return self._out(id, self._lire(id), *self._contexte_etudiants())

    def lister(self, demandeur: Profil, *, role: Role | None, q: str | None, groupe_id: str | None,
               actif: bool | None, pagination: Pagination) -> list[UtilisateurOut]:
        filtres = {}
        if role is not None:
            filtres["role"] = role.value
        if actif is not None:
            filtres["actif"] = actif
        etudiants, groupes, voix = self._contexte_etudiants()
        res = []
        for uid, u in self.depot.lister("utilisateurs", **filtres):
            etu = etudiants.get(uid) or {}
            if groupe_id and etu.get("groupe_id") != groupe_id:
                continue
            if not correspond(q, u.get("prenom"), u.get("nom"), u.get("email"), etu.get("matricule")):
                continue
            res.append(self._out(uid, u, etudiants, groupes, voix))
        res.sort(key=lambda o: (o.nom.casefold(), o.prenom.casefold()))
        return paginer(res, pagination)

    def detail(self, demandeur: Profil, id: str) -> UtilisateurOut:
        return self._un(id)

    def etudiants(self, demandeur: Profil, *, groupe_id: str | None, q: str | None, enrole: bool | None,
                  pagination: Pagination) -> list[EtudiantOut]:
        groupes_autorises = None
        if demandeur.role is Role.professeur:
            groupes_autorises = groupes_du_professeur(self.ctx, demandeur.id)
            if groupe_id and groupe_id not in groupes_autorises:
                raise refuse("Ce groupe ne fait pas partie de vos affectations.")
        etudiants, groupes, voix = self._contexte_etudiants()
        utilisateurs = dict(self.depot.lister("utilisateurs", role=Role.etudiant.value))
        res = []
        for uid, e in etudiants.items():
            u = utilisateurs.get(uid)
            if not u or not u.get("actif"):
                continue
            g = e.get("groupe_id")
            if groupe_id and g != groupe_id:
                continue
            if groupes_autorises is not None and g not in groupes_autorises:
                continue
            if enrole is not None and bool(e.get("enrole_visage")) != enrole:
                continue
            if not correspond(q, u.get("prenom"), u.get("nom"), e.get("matricule")):
                continue
            res.append(EtudiantOut(
                id=uid, prenom=u.get("prenom", ""), nom=u.get("nom", ""), matricule=e.get("matricule", ""),
                groupe_id=g or "", groupe=(groupes.get(g) or {}).get("libelle", ""),
                avatar_index=int(u.get("avatar_index", 0) or 0),
                enrole_visage=bool(e.get("enrole_visage")), enrole_voix=uid in voix,
            ))
        res.sort(key=lambda o: (o.groupe, o.nom.casefold(), o.prenom.casefold()))
        return paginer(res, pagination)

    # -------------------------------------------------------------- Écriture

    def _matricule_libre(self, matricule: str, sauf: str | None = None) -> None:
        if any(uid != sauf for uid, _ in self.depot.lister("etudiants", champs=[], matricule=matricule)):
            raise conflit("matricule_existant", "Ce matricule est déjà attribué.")

    def _groupe_existe(self, groupe_id: str) -> None:
        if self.depot.lire("groupes", groupe_id) is None:
            raise invalide("Groupe inconnu.")

    def creer(self, demandeur: Profil, donnees: UtilisateurCreate) -> UtilisateurCree:
        email = donnees.email.strip().lower()
        etudiant = donnees.role is Role.etudiant
        maintenant = self.ctx.maintenant()
        genere = donnees.mot_de_passe_initial is None
        mdp = mot_de_passe_temporaire() if genere else donnees.mot_de_passe_initial

        with self.depot.verrou():
            if etudiant:
                self._groupe_existe(donnees.groupe_id)
                self._matricule_libre(donnees.matricule)
            if self.depot.lister("utilisateurs", champs=[], email=email):
                raise conflit("email_existant", "Un compte utilise déjà cet email.")
            try:
                uid = self.ctx.comptes.creer(email=email, mot_de_passe=mdp,
                                             nom_affiche=f"{donnees.prenom} {donnees.nom}",
                                             actif=donnees.actif)
            except EmailExistant:
                raise conflit("email_existant", "Un compte utilise déjà cet email.")

            nb = len(self.depot.lister("utilisateurs", champs=[]))
            lot = Lot()
            lot.creer("utilisateurs", uid, {
                "email": email, "prenom": donnees.prenom, "nom": donnees.nom, "role": donnees.role.value,
                "actif": donnees.actif, "departement": None if etudiant else donnees.departement,
                "avatar_index": nb % 8, "cree_le": maintenant, "maj_le": maintenant,
                "cree_par": demandeur.id,
            })
            if etudiant:
                lot.creer("etudiants", uid, {
                    "utilisateur_id": uid, "matricule": donnees.matricule, "groupe_id": donnees.groupe_id,
                    "consentement_biometrique": False, "consentement_le": None,
                    "enrole_visage": False, "enrole_visage_le": None, "cree_le": maintenant,
                })
            elif donnees.role is Role.professeur:
                lot.creer("professeurs", uid, {"utilisateur_id": uid, "departement": donnees.departement,
                                               "cree_le": maintenant})
            journaliser(self.ctx, lot, demandeur, "compte", "compte.cree",
                        f"Compte {donnees.role.value} créé · {donnees.prenom} {donnees.nom}", {"uid": uid})
            try:
                self.ctx.comptes.definir_role(uid, donnees.role.value)
                self.depot.appliquer(lot)
            except Exception:
                # Pas de compte Auth sans profil.
                self.ctx.comptes.supprimer(uid)
                raise

        out = self._un(uid)
        extra = {"mot_de_passe_temporaire": mdp} if genere else {}
        return UtilisateurCree(**out.model_dump(), **extra)

    def modifier(self, demandeur: Profil, id: str, donnees: UtilisateurUpdate) -> UtilisateurOut:
        champs = donnees.model_dump(exclude_unset=True)
        with self.depot.verrou():
            u = self._lire(id)
            if u.get("suppression_en_cours"):
                raise conflit("suppression_en_cours", "Terminez la suppression du compte.")
            etudiant = u.get("role") == Role.etudiant.value
            if not etudiant and ({"groupe_id", "matricule"} & champs.keys()):
                raise invalide("groupe_id et matricule ne concernent que les étudiants.")
            if etudiant and champs.get("departement") is not None:
                raise invalide("departement ne concerne pas les étudiants.")
            for cle in ("prenom", "nom", "actif", "groupe_id", "matricule"):
                if cle in champs and champs[cle] is None:
                    raise invalide(f"{cle} ne peut pas être vide.")
            if champs.get("actif") is False and id == demandeur.id:
                raise conflit("conflit", "Vous ne pouvez pas désactiver votre propre compte.")
            if "groupe_id" in champs:
                self._groupe_existe(champs["groupe_id"])
            if "matricule" in champs:
                self._matricule_libre(champs["matricule"], sauf=id)

            lot = Lot()
            profil = {k: champs[k] for k in ("prenom", "nom", "actif", "departement") if k in champs}
            if profil:
                lot.maj("utilisateurs", id, {**profil, "maj_le": self.ctx.maintenant()})
            etu = {k: champs[k] for k in ("groupe_id", "matricule") if k in champs}
            if etu:
                lot.maj("etudiants", id, etu)
            if "departement" in champs and u.get("role") == Role.professeur.value:
                lot.maj("professeurs", id, {"departement": champs["departement"]})
            if not lot.operations:
                return self._un(id)
            changement_actif = "actif" in champs and champs["actif"] != u.get("actif")
            if changement_actif:
                action = "compte.reactive" if champs["actif"] else "compte.desactive"
                texte = f"Compte {'réactivé' if champs['actif'] else 'désactivé'} · {nom_court(u)}"
            else:
                action, texte = "compte.modifie", f"Compte modifié · {nom_court(u)}"
            journaliser(self.ctx, lot, demandeur, "compte", action, texte, {"uid": id})
            if changement_actif:
                self.ctx.comptes.activer(id, champs["actif"])
            self.depot.appliquer(lot)
        return self._un(id)

    def desactiver(self, demandeur: Profil, id: str) -> None:
        """Désactivation logique : rien n'est effacé (CONTRAT_FIRESTORE §5.6)."""
        if id == demandeur.id:
            raise conflit("conflit", "Vous ne pouvez pas désactiver votre propre compte.")
        u = self._lire(id)
        if not u.get("actif"):
            return
        self.modifier(demandeur, id, UtilisateurUpdate(actif=False))

    def supprimer_definitivement(self, demandeur: Profil, id: str) -> None:
        """Deux transactions courtes. Aucun appel Auth dans une transaction rejouable."""
        if demandeur.role is not Role.admin:
            raise refuse()
        if id == demandeur.id:
            raise conflit("compte_personnel", "Impossible de supprimer votre propre compte.")

        def verifier(depot):
            u = depot.lire("utilisateurs", id)
            if u is None:
                raise introuvable("Compte")
            role = Role(u["role"])
            liens = {
                Role.etudiant: (("absences", "etudiant_id"), ("reclamations", "etudiant_id")),
                Role.professeur: (("affectations", "professeur_id"), ("seances", "professeur_id"),
                                  ("absences", "professeur_id")),
                Role.admin: (("reclamations", "traitee_par"), ("seances", "validee_par"),
                             ("absences", "valide_par")),
            }
            for collection, champ in liens[role]:
                if depot.lister(collection, champs=[], **{champ: id}):
                    raise conflit("ressource_referencee",
                                  f"Suppression bloquée. Données liées dans {collection}.")
            if role is Role.etudiant:
                if any(id in (s.get("brouillon") or {})
                       for _, s in depot.lister("seances", champs=["brouillon"])):
                    raise conflit("ressource_referencee", "Cet étudiant figure dans un appel.")
            notes = depot.lister("notifications", champs=[], utilisateur_id=id)
            if len(notes) > 495:
                raise conflit("lot_trop_grand", "Trop de notifications pour une seule opération.")
            return u, notes

        def reserver(depot):
            u, _ = verifier(depot)
            if not u.get("suppression_en_cours"):
                lot = Lot()
                lot.maj("utilisateurs", id, {"suppression_en_cours": True, "actif": False})
                depot.appliquer(lot)

        def terminer(depot):
            u, notes = verifier(depot)
            if not u.get("suppression_en_cours"):
                raise conflit("compte_modifie", "Le compte a changé. Actualisez la liste.")
            lot = Lot()
            for nid, _ in notes:
                lot.supprimer("notifications", nid)
            for collection in ("etudiants", "professeurs", "empreintes_voix", "utilisateurs"):
                lot.supprimer(collection, id)
            journaliser(self.ctx, lot, demandeur, "compte", "compte.supprime",
                        "Compte supprimé définitivement", {"uid": id})
            depot.appliquer(lot)

        try:
            self.depot.atomique(reserver)
            # Un UID déjà absent est accepté pour reprendre après une coupure.
            self.ctx.comptes.supprimer(id)
            self.depot.atomique(terminer)
        except ApiError:
            raise
        except Exception as exc:
            raise ApiError(503, "suppression_incomplete",
                           "Suppression non confirmée. Actualisez et réessayez si le compte reste visible.") from exc
