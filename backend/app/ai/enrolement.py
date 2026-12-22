"""Enrôlement facial des étudiants — Personne 2.

Deux étapes bien séparées :

1. `preparer_reference(photos)` : calcul pur, sans aucune écriture.
   1 à 5 photos → exactement un visage par photo (detection, personne 1)
   → embeddings FaceNet → contrôle de cohérence → moyenne normalisée L2.
2. `EnrolementVisage.enroler(...)` : contrôles d'accès et de compte, calcul
   de la référence, puis écriture atomique dans `etudiants/{uid}` avec le
   journal. Si quoi que ce soit échoue, rien n'est écrit et l'ancienne
   référence reste en place.

La personne 3 branche `EnrolementVisage` dans `ServiceVisage.enroler_visage`.
Aucune photo ni aucun embedding n'est journalisé, renvoyé ou conservé
ailleurs que dans `etudiants/{uid}.embedding_visage`.
"""

from __future__ import annotations

from itertools import combinations
from typing import TYPE_CHECKING, Callable

from ..errors import ApiError
from ..repositories.depot import Lot
from ..repositories.profils import Profil
from ..schemas.communs import JournalType, Modalite, Role
from ..schemas.ia import EnrolementOut
from ..services.interfaces import Fichier
from . import detection, embeddings

if TYPE_CHECKING:
    import numpy as np

    from ..services.metier.commun import Contexte


MIN_PHOTOS = 1
MAX_PHOTOS = 5
# Distance euclidienne maximale entre deux photos du même étudiant.
# FaceNet (VGGFace2, vecteurs normalisés) : même personne ≈ 0,4 à 1,0,
# personnes différentes ≈ 1,2 et plus. Valeur volontairement tolérante
# pour ne pas refuser une vraie photo ; à calibrer avec la personne 3.
SEUIL_COHERENCE = 1.25


def _invalide(message: str) -> ApiError:
    return ApiError(422, "validation_echouee", message)


def verifier_coherence(observations, seuil: float = SEUIL_COHERENCE) -> None:
    """Toutes les photos doivent montrer la même personne."""
    for a, b in combinations(observations, 2):
        if embeddings.distance(a.embedding, b.embedding) > seuil:
            raise _invalide("Les photos ne semblent pas montrer la même personne.")


def preparer_reference(
    photos: list[Fichier],
) -> np.ndarray:
    """Préparer la référence biométrique d'un étudiant (sans écriture).

    Erreurs 422 : `aucun_visage`, `plusieurs_visages` (levées par la
    détection) et `validation_echouee` (nombre de photos, qualité,
    incohérence entre photos, embedding invalide).
    Sortie : vecteur float32 de 512 dimensions et de norme 1.
    """
    if not MIN_PHOTOS <= len(photos) <= MAX_PHOTOS:
        raise _invalide(f"Envoyez entre {MIN_PHOTOS} et {MAX_PHOTOS} photos.")

    visages = []
    for index, photo in enumerate(photos):
        trouves = detection.detecter(photo.contenu, index)
        if len(trouves) != 1:
            # `detecter` l'impose déjà ; on ne s'appuie pas dessus en silence.
            raise ApiError(422, "aucun_visage" if not trouves else "plusieurs_visages",
                           "La photo doit contenir exactement un visage.")
        visages.extend(trouves)

    observations = embeddings.extraire(visages)
    verifier_coherence(observations)
    return embeddings.reference(observations)


class EnrolementVisage:
    """Enrôlement facial persistant dans `etudiants/{uid}`."""

    def __init__(
        self,
        ctx: Contexte,
        preparer: Callable[[list[Fichier]], np.ndarray] = preparer_reference,
    ) -> None:
        self.ctx = ctx
        self.preparer = preparer

    @property
    def depot(self):
        return self.ctx.depot

    # ------------------------------------------------------------ contrôles

    @staticmethod
    def _verifier_demandeur(demandeur: Profil) -> None:
        if demandeur.role is not Role.admin or not demandeur.actif:
            raise ApiError(403, "acces_refuse", "Seul un administrateur peut enrôler un étudiant.")

    def _etudiant(self, etudiant_id: str) -> tuple[dict, dict]:
        """Compte étudiant existant et actif, sinon erreur (aucune écriture)."""
        u = self.depot.lire("utilisateurs", etudiant_id, champs=["prenom", "nom", "role", "actif"])
        if u is None:
            raise ApiError(404, "introuvable", "Étudiant introuvable.")
        if u.get("role") != Role.etudiant.value:
            raise _invalide("Ce compte n'est pas un compte étudiant.")
        if not u.get("actif", False):
            raise _invalide("Le compte de l'étudiant est désactivé.")
        # Jamais `embedding_visage` : seuls les champs utiles sont lus.
        e = self.depot.lire("etudiants", etudiant_id,
                            champs=["consentement_biometrique", "consentement_le", "enrole_visage"])
        if e is None:
            raise ApiError(404, "introuvable", "Fiche étudiant introuvable.")
        return u, e

    # ------------------------------------------------------------ enrôlement

    def enroler(self, demandeur: Profil, etudiant_id: str, photos: list[Fichier]) -> EnrolementOut:
        """Le consentement explicite est vérifié par la route (champ
        `consentement=true`, sinon 422 `consentement_requis`) ; il est
        enregistré ici avec l'embedding."""
        self._verifier_demandeur(demandeur)
        self._etudiant(etudiant_id)

        # Calcul long (détection + FaceNet) hors du verrou, sans écriture.
        ref = embeddings.verifier_embedding(self.preparer(photos))

        with self.depot.verrou():
            # L'état a pu changer pendant le calcul : on revérifie tout.
            u, e = self._etudiant(etudiant_id)
            maintenant = self.ctx.maintenant()
            deja_consenti = bool(e.get("consentement_biometrique")) and e.get("consentement_le")
            reenrolement = bool(e.get("enrole_visage"))
            lot = Lot()
            lot.maj("etudiants", etudiant_id, {
                "embedding_visage": ref.astype(float).tolist(),
                "enrole_visage": True,
                "enrole_visage_le": maintenant,
                "consentement_biometrique": True,
                "consentement_le": e["consentement_le"] if deja_consenti else maintenant,
            })
            self._journaliser(
                lot, demandeur,
                "enrolement.visage.renouvele" if reenrolement else "enrolement.visage",
                f"{'Ré-enrôlement' if reenrolement else 'Enrôlement'} facial · "
                f"{u.get('prenom', '')} {u.get('nom', '')}".strip(),
                {"etudiant_id": etudiant_id, "nb_photos": len(photos)},
            )
            self.depot.appliquer(lot)

        # Succès seulement si l'écriture est réellement visible.
        relu = self.depot.lire("etudiants", etudiant_id, champs=["enrole_visage", "enrole_visage_le"])
        if not relu or relu.get("enrole_visage") is not True or relu.get("enrole_visage_le") != maintenant:
            raise ApiError(503, "service_ia_indisponible", "L'enrôlement n'a pas pu être enregistré.")

        return EnrolementOut(
            etudiant_id=etudiant_id,
            modalite=Modalite.visage,
            enrole=True,
            nb_echantillons=len(photos),
            qualite=None,
        )

    # ------------------------------------------------------------ révocation

    def revoquer(self, demandeur: Profil, etudiant_id: str) -> None:
        """Retrait du consentement : l'embedding et le statut sont effacés.

        Possible même si le compte est désactivé (droit à l'effacement).
        """
        self._verifier_demandeur(demandeur)
        with self.depot.verrou():
            u = self.depot.lire("utilisateurs", etudiant_id, champs=["prenom", "nom", "role"])
            if u is None or u.get("role") != Role.etudiant.value \
                    or self.depot.lire("etudiants", etudiant_id, champs=["utilisateur_id"]) is None:
                raise ApiError(404, "introuvable", "Étudiant introuvable.")
            lot = Lot()
            lot.maj("etudiants", etudiant_id, {
                "embedding_visage": None,
                "enrole_visage": False,
                "enrole_visage_le": None,
                "consentement_biometrique": False,
                "consentement_le": None,
            })
            self._journaliser(lot, demandeur, "enrolement.visage.revoque",
                              f"Données faciales supprimées · {u.get('prenom', '')} {u.get('nom', '')}".strip(),
                              {"etudiant_id": etudiant_id})
            self.depot.appliquer(lot)

    def _journaliser(self, lot: Lot, demandeur: Profil, action: str, texte: str, details: dict) -> None:
        from ..services.metier.commun import journaliser

        journaliser(self.ctx, lot, demandeur, JournalType.enrolement.value, action, texte, details)
