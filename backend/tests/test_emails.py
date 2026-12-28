"""Emails aux étudiants : absence enregistrée et seuil d'absences atteint.

Aucun email réel n'est envoyé : `EmailMemoire` capture les messages et un
faux serveur SMTP remplace `smtplib.SMTP`.
"""

from datetime import datetime, timezone

import pytest
from pydantic import ValidationError

from app.config import AuthMode, DataBackend, Settings
from app.main import construire_emails
from app.repositories.comptes import MemoireComptes
from app.repositories.depot import MemoireDepot
from app.services import emails as module_emails
from app.services.emails import (
    ClientSmtp, EmailArrierePlan, EmailDesactive, EmailMemoire, MessageEmail,
)
from app.services.metier import Contexte
from app.services.metier.emails_etudiants import _date_locale, message_absence

from .conftest import bearer
from .test_metier import CRYPTO, valider

A = bearer("a1")


@pytest.fixture
def boite(contexte):
    contexte.emails = EmailMemoire()
    return contexte.emails


# ------------------------------------------------------------ Validation d'un appel

def test_desactive_par_defaut(contexte, client):
    assert isinstance(contexte.emails, EmailDesactive)
    assert valider(client, absents={"e24"}).status_code == 200


def test_un_email_par_absent(boite, client, donnees):
    r = valider(client, absents={"e22", "e24"})
    assert r.status_code == 200, r.text
    absences = [m for m in boite.envoyes if m.sujet.startswith("Absence enregistrée")]
    assert sorted(m.destinataire for m in absences) == ["r.filali@fstg.ac.ma", "s.hajji@fstg.ac.ma"]
    assert {m.uid for m in absences} == {"e22", "e24"}
    m = next(m for m in absences if m.uid == "e24")
    assert m.sujet == "Absence enregistrée · Cryptographie"
    assert "Bonjour Reda" in m.texte and "Salle B12" in m.texte and "Pr. K. Benjelloun" in m.texte
    assert "décembre 2026 à" in m.texte
    assert "score" not in m.texte.lower() and "distance" not in m.texte.lower()


def test_aucun_email_sans_absent(boite, client):
    assert valider(client).status_code == 200
    assert boite.envoyes == []


def test_aucun_email_si_validation_refusee(boite, client):
    assert valider(client, absents={"e24"}).status_code == 200
    n = len(boite.envoyes)
    r = valider(client, absents={"e22"})  # séance déjà validée
    assert r.status_code == 409
    assert len(boite.envoyes) == n


def test_email_de_seuil(boite, client):
    client.put("/api/parametres", headers=A, json={
        "seuil_bas": 0.9, "seuil_haut": 1.1, "voix_seuil_present": 0.75, "voix_seuil_verifier": 0.55,
        "poids_visage": 0.6, "poids_voix": 0.4, "seuil_absences": 1})
    deja = [a for a in client.get("/api/absences?etudiant_id=e24", headers=A).json()
            if a["module"] == "Cryptographie"]
    assert valider(client, absents={"e24"}).status_code == 200
    seuils = [m for m in boite.envoyes if m.sujet.startswith("Seuil d'absences atteint")]
    if deja:  # seuil déjà dépassé avant : pas de nouvel email (comme la notification)
        assert seuils == []
    else:
        assert len(seuils) == 1 and seuils[0].destinataire == "r.filali@fstg.ac.ma"
        assert "1 absences non justifiées en Cryptographie" in seuils[0].texte


def test_etudiant_sans_email_ignore(boite, client, donnees):
    donnees["utilisateurs"]["e24"]["email"] = ""
    assert valider(client, absents={"e24", "e22"}).status_code == 200
    assert {m.uid for m in boite.envoyes} == {"e22"}


# ------------------------------------------------------------ Contenu

def _ctx_utc():
    return Contexte(depot=MemoireDepot({}), comptes=MemoireComptes({}), fuseau="UTC")


def test_date_en_francais():
    d = datetime(2026, 12, 18, 10, 30, tzinfo=timezone.utc)
    assert _date_locale(_ctx_utc(), d) == "vendredi 18 décembre 2026 à 10:30"


def test_html_echappe():
    s = {"debut": datetime(2026, 12, 18, 10, 30, tzinfo=timezone.utc),
         "module_libelle": "<b>Crypto</b>", "salle": "B12", "professeur_nom": "Pr. X & Y"}
    m = message_absence(_ctx_utc(), "e9", {"email": "a@b.c", "prenom": "<script>"}, s)
    assert "<script>" not in m.html and "&lt;script&gt;" in m.html
    assert "<b>Crypto</b>" not in m.html and "&lt;b&gt;Crypto&lt;/b&gt;" in m.html
    assert "Pr. X &amp; Y" in m.html


# ------------------------------------------------------------ SMTP

class FauxSmtp:
    instances = []

    def __init__(self, hote, port, timeout):
        self.hote, self.port, self.timeout = hote, port, timeout
        self.tls = self.login_avec = None
        self.envoyes = []
        FauxSmtp.instances.append(self)

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False

    def starttls(self, context):
        self.tls = context

    def login(self, utilisateur, mot_de_passe):
        self.login_avec = (utilisateur, mot_de_passe)

    def send_message(self, message):
        if message["To"] == "refuse@exemple.com":
            raise module_emails.smtplib.SMTPRecipientsRefused({message["To"]: (550, b"no")})
        self.envoyes.append(message)


def _message(dest="etu@gmail.com"):
    return MessageEmail(destinataire=dest, sujet="Sujet", texte="Texte", html="<p>Texte</p>", uid="e1")


def _client():
    return ClientSmtp(hote="smtp.gmail.com", port=587, utilisateur="app@gmail.com",
                      mot_de_passe="abcdabcdabcdabcd", nom_expediteur="SmartAttendance")


def test_client_smtp(monkeypatch):
    FauxSmtp.instances.clear()
    monkeypatch.setattr(module_emails.smtplib, "SMTP", FauxSmtp)
    _client().envoyer_maintenant([_message(), _message("refuse@exemple.com"), _message("autre@gmail.com")])
    (smtp,) = FauxSmtp.instances  # une seule connexion pour le lot
    assert (smtp.hote, smtp.port) == ("smtp.gmail.com", 587)
    assert smtp.tls is not None  # STARTTLS avant le login
    assert smtp.login_avec == ("app@gmail.com", "abcdabcdabcdabcd")
    assert [m["To"] for m in smtp.envoyes] == ["etu@gmail.com", "autre@gmail.com"]
    m = smtp.envoyes[0]
    assert m["From"] == "SmartAttendance <app@gmail.com>"
    assert m.get_content_type() == "multipart/alternative"


def test_arriere_plan_ne_propage_jamais(monkeypatch):
    class Panne(FauxSmtp):
        def login(self, *a):
            raise module_emails.smtplib.SMTPAuthenticationError(535, b"bad")

    monkeypatch.setattr(module_emails.smtplib, "SMTP", Panne)
    envoi = EmailArrierePlan(_client())
    envoi.envoyer([_message()])  # ne lève rien
    envoi.fermer()               # attend la fin du fil : l'échec a été journalisé


def test_echec_smtp_n_annule_pas_l_appel(monkeypatch, contexte, client, donnees):
    def panne(*a, **k):
        raise OSError("réseau coupé")

    monkeypatch.setattr(module_emails.smtplib, "SMTP", panne)
    envoi = EmailArrierePlan(_client())
    contexte.emails = envoi
    r = valider(client, absents={"e24"})
    envoi.fermer()
    assert r.status_code == 200
    assert donnees["seances"][CRYPTO]["statut"] == "validee"


# ------------------------------------------------------------ Configuration

def _settings(**v):
    return Settings(_env_file=None, auth_mode=AuthMode.dev, data_backend=DataBackend.memoire, **v)


def test_configuration():
    assert isinstance(construire_emails(_settings()), EmailDesactive)
    with pytest.raises(ValidationError):
        _settings(email_enabled=True, smtp_user="app@gmail.com")
    s = _settings(email_enabled=True, smtp_user="app@gmail.com", smtp_password="abcdabcdabcdabcd")
    assert "abcdabcdabcdabcd" not in repr(s)  # secret masqué
    envoi = construire_emails(s)
    assert isinstance(envoi, EmailArrierePlan)
    assert envoi.client.utilisateur == "app@gmail.com"
    envoi.fermer()
