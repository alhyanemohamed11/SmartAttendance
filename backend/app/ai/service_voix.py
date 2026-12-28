"""Intégration du pipeline de reconnaissance vocale.

Responsable : Personne 4.
"""

from ..errors import ApiError
from ..repositories.depot import Lot
from ..repositories.profils import Profil
from ..schemas.communs import AppelMode, JournalType, Metrique, Modalite, Role, SeanceStatut
from ..schemas.ia import (EnrolementOut, ReconnaissanceOut,
                          ReconnaissanceSegmentOut, ResultatReconnaissance)
from ..services.interfaces import Fichier
from ..services.metier.commun import Contexte, journaliser
from ..services.metier.parametres import ParametresMetier
from ..services.metier.referentiel import membres
from . import voix

MIN_ECHANTILLONS = 3


def _indisponible() -> ApiError:
    return ApiError(503, "service_ia_indisponible", "Le service vocal n'est pas disponible.")


def _invalide(message: str) -> ApiError:
    return ApiError(422, "validation_echouee", message)


def _embedding(audio: Fichier):
    try:
        return voix.extraire_embedding(audio.contenu)
    except voix.AudioInvalide:
        raise
    except (ImportError, OSError, RuntimeError) as e:
        raise _indisponible() from e


class ServiceVoix:
    def __init__(self, ctx: Contexte | None = None) -> None:
        self.ctx = ctx  # sans contexte : réponse 503

    def enroler_voix(self, demandeur: Profil, etudiant_id: str,
                     audios: list[Fichier]) -> EnrolementOut:
        if self.ctx is None:
            raise _indisponible()
        if demandeur.role is not Role.admin:
            raise ApiError(403, "acces_refuse", "Réservé à l'administration.")

        u = self.ctx.depot.lire("utilisateurs", etudiant_id)
        if u is None or u.get("role") != Role.etudiant.value:
            raise ApiError(404, "introuvable", "Étudiant introuvable.")
        if not u.get("actif"):
            raise _invalide("Le compte étudiant est désactivé.")
        if len(audios) < MIN_ECHANTILLONS:
            raise _invalide(f"Au moins {MIN_ECHANTILLONS} enregistrements sont nécessaires.")

        try:
            embeddings = [_embedding(a) for a in audios]
            reference, coherence = voix.construire_reference(embeddings)
        except voix.AudioInvalide as e:
            raise _invalide(str(e)) from e

        maintenant = self.ctx.maintenant()
        ancien = self.ctx.depot.lire("empreintes_voix", etudiant_id, champs=["cree_le"])
        lot = Lot()
        lot.ecrire("empreintes_voix", etudiant_id, {
            "etudiant_id": etudiant_id,
            "embedding": [float(x) for x in reference],
            "modele": voix.MODELE_NOM,
            "nb_echantillons": len(embeddings),
            "cree_le": (ancien or {}).get("cree_le", maintenant),
            "maj_le": maintenant,
        })
        journaliser(self.ctx, lot, demandeur, "compte", "voix.enrolement",
                    "Empreinte vocale enregistrée")
        self.ctx.depot.appliquer(lot)

        return EnrolementOut(
            etudiant_id=etudiant_id, modalite=Modalite.voix, enrole=True,
            nb_echantillons=len(embeddings), qualite=round(coherence, 3),
        )

    def revoquer_voix(self, demandeur: Profil, etudiant_id: str) -> None:
        """Supprime l'empreinte vocale sans modifier les données faciales."""
        if self.ctx is None:
            raise _indisponible()
        if demandeur.role is not Role.admin or not demandeur.actif:
            raise ApiError(403, "acces_refuse", "Réservé à l'administration.")

        with self.ctx.depot.verrou():
            utilisateur = self.ctx.depot.lire(
                "utilisateurs", etudiant_id, champs=["role"]
            )
            if utilisateur is None or utilisateur.get("role") != Role.etudiant.value:
                raise ApiError(404, "introuvable", "Étudiant introuvable.")

            lot = Lot()
            lot.supprimer("empreintes_voix", etudiant_id)
            journaliser(
                self.ctx, lot, demandeur, JournalType.enrolement.value,
                "voix.revoquee", "Empreinte vocale supprimée",
                {"etudiant_id": etudiant_id},
            )
            self.ctx.depot.appliquer(lot)

    def reconnaitre_voix(self, demandeur: Profil, seance_id: str,
                         audios: list[Fichier]) -> ReconnaissanceOut:
        if self.ctx is None:
            raise _indisponible()

        seance = self.ctx.depot.lire("seances", seance_id)
        if seance is None:
            raise ApiError(404, "introuvable", "Séance introuvable.")
        est_son_prof = (demandeur.role is Role.professeur
                        and seance["professeur_id"] == demandeur.id)
        if not (est_son_prof or demandeur.role is Role.admin):
            raise ApiError(403, "acces_refuse", "Accès refusé.")
        if seance.get("statut") == SeanceStatut.validee.value:
            raise ApiError(409, "seance_deja_validee", "La séance est déjà validée.")

        observations = []
        for audio in audios:
            try:
                observations.append(_embedding(audio))
            except voix.AudioInvalide:
                continue
        if not observations:
            raise _invalide("Aucun audio exploitable : parlez au moins 2 secondes.")

        ids = [uid for uid, _ in membres(self.ctx, seance["groupe_id"])]
        references = {}
        for uid in ids:
            doc = self.ctx.depot.lire("empreintes_voix", uid, champs=["embedding"])
            if doc and doc.get("embedding"):
                references[uid] = doc["embedding"]

        p = ParametresMetier(self.ctx).valeurs()
        present, verifier = p.voix_seuil_present, p.voix_seuil_verifier
        propositions = voix.comparer_voix(observations, ids, references, present, verifier)

        return ReconnaissanceOut(
            seance_id=seance_id, mode=AppelMode.voix,
            metrique=Metrique.similarite_cosinus,
            seuils={"present": present, "verifier": verifier},
            nb_photos=0, nb_visages_detectes=0,
            resultats=[ResultatReconnaissance(etudiant_id=r.etudiant_id,
                                              statut=r.statut, score=r.score)
                       for r in propositions],
        )

    def reconnaitre_segment_voix(
        self, demandeur: Profil, seance_id: str, etudiant_attendu_id: str,
        etudiants_reconnus: list[str], audio: Fichier,
    ) -> ReconnaissanceSegmentOut:
        """Analyse un segment en mémoire sans écrire de brouillon ni d'absence."""
        if self.ctx is None:
            raise _indisponible()

        seance = self.ctx.depot.lire("seances", seance_id)
        if seance is None:
            raise ApiError(404, "introuvable", "Séance introuvable.")
        if not (demandeur.role is Role.professeur
                and demandeur.actif
                and seance["professeur_id"] == demandeur.id):
            raise ApiError(403, "acces_refuse", "Accès refusé.")
        if seance.get("statut") == SeanceStatut.validee.value:
            raise ApiError(409, "seance_deja_validee", "La séance est déjà validée.")

        ids = [uid for uid, _ in membres(self.ctx, seance["groupe_id"])]
        ids_set = set(ids)
        reconnus = set(etudiants_reconnus)
        if (etudiant_attendu_id not in ids_set or
                any(uid not in ids_set for uid in reconnus) or
                len(reconnus) != len(etudiants_reconnus)):
            raise _invalide("Les étudiants doivent appartenir au groupe de la séance.")

        # Un seul profil vocal est consulté, même si la voix ne correspond pas.
        uid = etudiant_attendu_id
        p = ParametresMetier(self.ctx).valeurs()
        present, verifier = p.voix_seuil_present, p.voix_seuil_verifier
        resultat = ResultatReconnaissance(
            etudiant_id=uid, statut=voix.StatutIA.a_verifier, score=None,
        )
        doc = self.ctx.depot.lire("empreintes_voix", uid, champs=["embedding"])
        if doc and doc.get("embedding"):
            try:
                # Seuil expérimental réservé aux réponses courtes de cet appel.
                observation = voix.extraire_embedding(audio.contenu, minimum_s=0.4)
            except voix.AudioInvalide:
                pass
            except (ImportError, OSError, RuntimeError) as exc:
                raise _indisponible() from exc
            else:
                match = voix.comparer_voix(
                    [observation], [uid], {uid: doc["embedding"]}, present, verifier,
                )[0]
                resultat.score = match.score
                if match.statut is voix.StatutIA.present:
                    resultat.statut = voix.StatutIA.present

        return ReconnaissanceSegmentOut(
            seance_id=seance_id,
            seuils={"present": present, "verifier": verifier},
            resultats=[resultat],
        )
