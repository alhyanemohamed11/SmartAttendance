import unittest
import wave
import io
from unittest.mock import patch
from types import SimpleNamespace
from app.ai.appel_continu import analyser, traiter, pcm
from app.errors import ApiError


class TestDictee(unittest.TestCase):
    def test_phrases(self):
        for phrase, nom, rep in [
            ("Bilal Akensouss", "actuel", ""),
            ("Akensous Bilal, présent !", "actuel", "present"),
            ("Amal Amrani absente", "suivant", "absent"),
            ("PRÉSENTE", "", "present"), ("absent", "", "absent"),
            ("pas présent", "", ""), ("présent ?", "", ""),
            ("", "", ""), ("présent absent", "", ""),
            ("autre personne présente", "", ""), ("Bilal", "", ""),
        ]:
            with self.subTest(phrase=phrase):
                self.assertEqual(analyser(phrase, "Bilal Akensouss", "Amal Amrani"),
                                 {"nom": nom, "reponse": rep})

    def test_ambigu(self):
        self.assertEqual(analyser("Ali El Amri", "Ali El Amri", "Ali El Amri")["nom"], "")

    def test_wav(self):
        b = io.BytesIO()
        with wave.open(b, "wb") as f:
            f.setparams((1, 2, 16000, 0, "NONE", ""))
            f.writeframes(bytes(32000))
        self.assertEqual(len(pcm(b.getvalue())), 16000)
        with patch("app.ai.appel_continu.modele") as model:
            model.return_value.transcribe.return_value = ([SimpleNamespace(
                text="Bilal Akensouss présent", no_speech_prob=.05)], None)
            self.assertEqual(traiter(b.getvalue(), "Bilal Akensouss", "")["reponse"], "present")
        with self.assertRaises(ApiError):
            traiter(b"invalid", "Bilal Akensouss", "")


if __name__ == "__main__":
    unittest.main()
