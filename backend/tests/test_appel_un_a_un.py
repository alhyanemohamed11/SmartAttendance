"""Tests sans Firebase, micro ni téléchargement du modèle."""
from types import SimpleNamespace as Obj
from unittest import TestCase
from unittest.mock import Mock, patch

import numpy as np

from app.ai import service_voix as svc
from app.schemas.communs import Role, StatutIA


class TestAppelUnAUn(TestCase):
    def verifier(self, index, attendu, enrole=True):
        profil = Obj(role=Role.professeur, actif=True, id="prof")
        base = np.eye(2, 192, dtype=np.float32)
        lectures = []

        def lire(collection, uid, **kwargs):
            if collection == "seances":
                return {"professeur_id": "prof", "groupe_id": "g"}
            self.assertEqual(collection, "empreintes_voix")
            lectures.append(uid)
            return {"embedding": base[0].tolist()} if enrole else None

        service = svc.ServiceVoix(Obj(depot=Obj(lire=lire)))
        params = Mock()
        params.return_value.valeurs.return_value = Obj(
            voix_seuil_present=0.75, voix_seuil_verifier=0.55)
        with (patch.object(svc, "membres", return_value=[("bilal", {}), ("autre", {})]),
              patch.object(svc, "ParametresMetier", params),
              patch.object(svc.voix, "extraire_embedding") as extraction):
            if index is None:
                extraction.side_effect = svc.voix.AudioInvalide("Silence")
            else:
                extraction.return_value = base[index]
            sortie = service.reconnaitre_segment_voix(
                profil, "s", "bilal", [], Obj(contenu=b"test"))
            self.assertEqual(lectures, ["bilal"])
            self.assertEqual([(r.etudiant_id, r.statut) for r in sortie.resultats],
                             [("bilal", attendu)])
            if enrole:
                extraction.assert_called_once_with(b"test", minimum_s=0.4)
            else:
                extraction.assert_not_called()

    def test_attendu(self):
        self.verifier(0, StatutIA.present)

    def test_autre_voix(self):
        self.verifier(1, StatutIA.a_verifier)

    def test_silence(self):
        self.verifier(None, StatutIA.a_verifier)

    def test_sans_empreinte(self):
        self.verifier(0, StatutIA.a_verifier, enrole=False)
