"""Intégration du pipeline de reconnaissance faciale.

Responsable : Personne 3 (enrôlement avec la personne 2).

Enrôlement : délégué à `EnrolementVisage` (personne 2), qui vérifie les
droits, calcule la référence et l'écrit atomiquement dans `etudiants/{uid}`.

Appel facial (CONTRAT_IA.md §10) :
1. vérifier le professeur et la séance ;
2. refuser une séance déjà validée ;
3. charger les étudiants actifs du groupe ;
4. charger leurs références faciales valides et consenties ;
5. lire les seuils faciaux enregistrés ;
6. extraire les frames de la vidéo (personne 1) ;
7. détecter les visages (personne 1) ;
8. extraire les embeddings temporaires (personne 2) ;
9. comparer et fusionner (personne 3) ;
10. retourner les propositions, sans écrire d'absence.

Sans contexte métier, ou si les bibliothèques ou modèles IA ne peuvent pas
être chargés, le service répond 503 `service_ia_indisponible` : le mobile
bascule alors sur l'appel manuel. Aucun résultat fictif n'est renvoyé.
"""

from __future__ import annotations

import logging
from typing import TYPE_CHECKING, Callable

from ..errors import ApiError
from ..repositories.profils import Profil
from ..schemas.communs import AppelMode, Metrique, Role, SeanceStatut
from ..schemas.ia import EnrolementOut, ReconnaissanceOut, ResultatReconnaissance
from ..services.interfaces import Fichier

if TYPE_CHECKING:
    from ..services.metier.commun import Contexte

logger = logging.getLogger(__name__)

# Champs lus pour la comparaison : jamais renvoyés au client ni journalisés.
CHAMPS_REFERENCE = ("groupe_id", "consentement_biometrique", "enrole_visage", "embedding_visage")

# Erreurs techniques d'un moteur IA absent ou cassé (bibliothèque non
# installée, modèle impossible à charger ou à télécharger).
ERREURS_MOTEUR = (ImportError, OSError, RuntimeError)


def _indisponible(message: str = "Le service facial n'est pas encore disponible.") -> ApiError:
    return ApiError(503, "service_ia_indisponible", message)


def _par_defaut_frames(contenu: bytes):
    from .video import extraire_frames

    return extraire_frames(contenu)


def _par_defaut_detecter(frame):
    from .detection import detecter_frame

    return detecter_frame(frame)


def _par_defaut_extraire(visages):
    from .embeddings import extraire

    return extraire(visages)


def _par_defaut_comparer(*args, **kwargs):
    from .reconnaissance import comparer

    return comparer(*args, **kwargs)


class ServiceVisage:
    """Service facial : enrôlement (photos) et appel (vidéo).

    Les étapes du pipeline sont injectables pour les tests ; par défaut ce
    sont les modules des personnes 1, 2 et 3.
    """

    def __init__(
        self,
        ctx: Contexte | None = None,
        *,
        frames: Callable | None = None,
        detecter: Callable | None = None,
        extraire: Callable | None = None,
        comparer: Callable | None = None,
        enrolement: Callable | None = None,
    ) -> None:
        self.ctx = ctx
        self._frames = frames or _par_defaut_frames
        self._detecter = detecter or _par_defaut_detecter
        self._extraire = extraire or _par_defaut_extraire
        self._comparer = comparer or _par_defaut_comparer
        self._enrolement = enrolement

    # ------------------------------------------------------------ enrôlement

    def enroler_visage(
        self,
        demandeur: Profil,
        etudiant_id: str,
        photos: list[Fichier],
    ) -> EnrolementOut:
        """Enrôlement facial persistant (module de la personne 2).

        Le consentement est exigé par la route ; `EnrolementVisage` vérifie
        l'administrateur, le compte étudiant, calcule la référence avant
        toute écriture puis l'enregistre atomiquement.
        """
        if self.ctx is None:
            raise _indisponible()
        try:
            if self._enrolement is not None:
                enrolement = self._enrolement(self.ctx)
            else:
                from .enrolement import EnrolementVisage

                enrolement = EnrolementVisage(self.ctx)
            return enrolement.enroler(demandeur, etudiant_id, photos)
        except ApiError:
            raise
        except ERREURS_MOTEUR:
            logger.exception("Moteur facial indisponible pendant l'enrôlement")
            raise _indisponible("Le moteur de reconnaissance faciale est indisponible.") from None

    # ------------------------------------------------------------ appel

    def _seance(self, demandeur: Profil, seance_id: str) -> dict:
        if demandeur.role is not Role.professeur or not demandeur.actif:
            raise ApiError(403, "acces_refuse", "Seul un professeur peut lancer la reconnaissance.")
        s = self.ctx.depot.lire("seances", seance_id)
        if s is None:
            raise ApiError(404, "introuvable", "Séance introuvable.")
        if s.get("professeur_id") != demandeur.id:
            raise ApiError(403, "acces_refuse", "Seul le professeur de la séance peut faire l'appel.")
        if s.get("statut") == SeanceStatut.validee.value:
            raise ApiError(409, "seance_deja_validee", "L'appel de cette séance est déjà validé.")
        return s

    def _seuils(self) -> tuple[float, float]:
        from ..services.metier.parametres import ParametresMetier
        from .reconnaissance import verifier_seuils

        try:
            p = ParametresMetier(self.ctx).valeurs()
            verifier_seuils(p.seuil_bas, p.seuil_haut)
        except ValueError:
            logger.exception("Seuils faciaux invalides dans les paramètres")
            raise _indisponible("Les seuils de reconnaissance faciale sont mal configurés.") from None
        return p.seuil_bas, p.seuil_haut

    def _etudiants_et_references(self, groupe_id: str) -> tuple[list[str], dict]:
        """Étudiants actifs du groupe et références valides et consenties."""
        import numpy as np

        from ..services.metier.referentiel import membres

        ids = [uid for uid, _ in membres(self.ctx, groupe_id)]
        fiches = dict(self.ctx.depot.lister("etudiants", champs=CHAMPS_REFERENCE, groupe_id=groupe_id))
        references = {}
        for uid in ids:
            e = fiches.get(uid) or {}
            emb = e.get("embedding_visage")
            if e.get("consentement_biometrique") is True and e.get("enrole_visage") is True and emb:
                references[uid] = np.asarray(emb, dtype=np.float32)
        return ids, references

    def reconnaitre(
        self,
        demandeur: Profil,
        seance_id: str,
        video: Fichier,
    ) -> ReconnaissanceOut:
        """Proposer les présences d'une séance à partir d'une courte vidéo.

        Ne crée aucune absence et ne modifie pas la séance : le professeur
        vérifie puis valide l'appel (`POST /api/absences/valider`).
        """
        if self.ctx is None:
            raise _indisponible()

        s = self._seance(demandeur, seance_id)
        seuil_bas, seuil_haut = self._seuils()

        try:
            ids, references = self._etudiants_et_references(s["groupe_id"])

            nb_frames = 0
            visages = []
            for frame in self._frames(video.contenu):
                nb_frames += 1
                visages.extend(self._detecter(frame))
            if nb_frames == 0:
                raise ApiError(422, "video_invalide", "Aucune image exploitable dans la vidéo.")
            nb_visages = len(visages)

            observations = self._extraire(visages)
            propositions = self._comparer(
                observations, ids, references, seuil_bas=seuil_bas, seuil_haut=seuil_haut,
            )
        except ApiError:
            raise
        except ERREURS_MOTEUR:
            logger.exception("Moteur facial indisponible pendant la reconnaissance")
            raise _indisponible("Le moteur de reconnaissance faciale est indisponible.") from None
        finally:
            # Rien n'est conservé : ni la vidéo, ni les frames, ni les embeddings.
            visages = observations = references = None  # noqa: F841

        return ReconnaissanceOut(
            seance_id=seance_id,
            mode=AppelMode.visage,
            metrique=Metrique.distance_euclidienne,
            seuils={"bas": seuil_bas, "haut": seuil_haut},
            nb_photos=nb_frames,
            nb_visages_detectes=nb_visages,
            resultats=[
                ResultatReconnaissance(etudiant_id=p.etudiant_id, statut=p.statut, score=p.score)
                for p in propositions
            ],
        )
