"""Envoi d'emails aux étudiants (absence enregistrée, seuil atteint).

Par défaut l'envoi est désactivé (`EMAIL_ENABLED=false`) : les notifications
restent visibles dans l'application et rien ne part par email.

Activé, l'envoi passe par le serveur SMTP de Gmail avec un « mot de passe
d'application » du compte expéditeur (jamais le vrai mot de passe Gmail,
jamais dans Git : uniquement dans `backend/.env`).

Les emails partent **après** l'enregistrement de l'appel, dans un fil
d'exécution séparé : un échec d'envoi (réseau, quota Gmail, adresse
invalide) est journalisé mais n'annule jamais l'appel déjà validé ni ne
ralentit la réponse au professeur.
"""

from __future__ import annotations

import logging
import smtplib
import ssl
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from email.message import EmailMessage
from email.utils import formataddr, make_msgid
from typing import Protocol

logger = logging.getLogger("smartattendance.email")


@dataclass(frozen=True)
class MessageEmail:
    """Un email à envoyer. `uid` sert uniquement aux journaux (jamais l'adresse)."""

    destinataire: str
    sujet: str
    texte: str
    html: str
    uid: str = ""


class EnvoiEmail(Protocol):
    actif: bool

    def envoyer(self, messages: list[MessageEmail]) -> None:
        """Planifier l'envoi ; ne lève jamais d'exception vers l'appelant."""


class EmailDesactive:
    """`EMAIL_ENABLED=false` : aucun email n'est envoyé."""

    actif = False

    def envoyer(self, messages: list[MessageEmail]) -> None:
        if messages:
            logger.debug("Envoi d'emails désactivé : %d message(s) ignoré(s)", len(messages))


class EmailMemoire:
    """Pour les tests : garde les messages en mémoire."""

    actif = True

    def __init__(self) -> None:
        self.envoyes: list[MessageEmail] = []

    def envoyer(self, messages: list[MessageEmail]) -> None:
        self.envoyes.extend(messages)


class ClientSmtp:
    """Connexion SMTP chiffrée (STARTTLS) authentifiée par mot de passe d'application."""

    def __init__(self, *, hote: str, port: int, utilisateur: str, mot_de_passe: str,
                 nom_expediteur: str, delai: float = 20.0) -> None:
        self.hote = hote
        self.port = port
        self.utilisateur = utilisateur
        self._mot_de_passe = mot_de_passe
        self.nom_expediteur = nom_expediteur
        self.delai = delai

    def _construire(self, m: MessageEmail) -> EmailMessage:
        e = EmailMessage()
        e["From"] = formataddr((self.nom_expediteur, self.utilisateur))
        e["To"] = m.destinataire
        e["Subject"] = m.sujet
        e["Message-ID"] = make_msgid(domain=self.utilisateur.rsplit("@", 1)[-1])
        e.set_content(m.texte)
        e.add_alternative(m.html, subtype="html")
        return e

    def envoyer_maintenant(self, messages: list[MessageEmail]) -> None:
        """Envoi synchrone, une seule connexion pour tout le lot."""
        contexte = ssl.create_default_context()
        with smtplib.SMTP(self.hote, self.port, timeout=self.delai) as smtp:
            smtp.starttls(context=contexte)
            smtp.login(self.utilisateur, self._mot_de_passe)
            for m in messages:
                try:
                    smtp.send_message(self._construire(m))
                    logger.info("Email envoyé uid=%s sujet=%r", m.uid or "-", m.sujet)
                except smtplib.SMTPException:
                    # Un destinataire refusé n'empêche pas les autres envois.
                    logger.exception("Email refusé uid=%s", m.uid or "-")


class EmailArrierePlan:
    """Envoie les lots dans un fil séparé, dans l'ordre, sans bloquer la requête."""

    actif = True

    def __init__(self, client: ClientSmtp) -> None:
        self.client = client
        self._executeur = ThreadPoolExecutor(max_workers=1, thread_name_prefix="emails")

    def envoyer(self, messages: list[MessageEmail]) -> None:
        if not messages:
            return
        try:
            self._executeur.submit(self._envoyer, list(messages))
        except RuntimeError:  # exécuteur arrêté (fin du processus)
            logger.error("Envoi d'emails impossible : service arrêté (%d message(s))", len(messages))

    def _envoyer(self, messages: list[MessageEmail]) -> None:
        try:
            self.client.envoyer_maintenant(messages)
        except (OSError, smtplib.SMTPException):
            # Réseau coupé, identifiants refusés, quota Gmail… : journalisé, jamais propagé.
            logger.exception("Échec d'envoi de %d email(s)", len(messages))

    def fermer(self) -> None:
        self._executeur.shutdown(wait=True)
