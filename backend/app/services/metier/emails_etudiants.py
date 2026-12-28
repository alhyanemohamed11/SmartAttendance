"""Contenu des emails envoyés aux étudiants.

Aucune donnée biométrique ni score IA n'est envoyé : seulement le module,
la date, la salle et le professeur, déjà visibles par l'étudiant dans
l'application. Tout texte venant de la base est échappé dans le HTML.
"""

from __future__ import annotations

from datetime import datetime
from html import escape

from ..emails import MessageEmail
from .commun import Contexte

_JOURS = ["lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche"]
_MOIS = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août",
         "septembre", "octobre", "novembre", "décembre"]

_PIED = ("Ceci est un message automatique de SmartAttendance (FSTG Marrakech). "
         "Merci de ne pas y répondre.")


def _date_locale(ctx: Contexte, d: datetime) -> str:
    """« vendredi 18 décembre 2026 à 10:30 » dans le fuseau de l'établissement."""
    l = d.astimezone(ctx.tz)
    return f"{_JOURS[l.weekday()]} {l.day} {_MOIS[l.month - 1]} {l.year} à {l:%H:%M}"


def _html(titre: str, salutation: str, paragraphes: list[str], lignes: list[tuple[str, str]],
          conclusion: str) -> str:
    """Gabarit HTML sobre ; `paragraphes`, `lignes` et `conclusion` sont déjà échappés."""
    tableau = "".join(
        f'<tr><td style="padding:4px 12px 4px 0;color:#555">{k}</td>'
        f'<td style="padding:4px 0"><strong>{v}</strong></td></tr>'
        for k, v in lignes
    )
    corps = "".join(f"<p>{p}</p>" for p in paragraphes)
    return (
        '<!DOCTYPE html><html lang="fr"><body style="font-family:Arial,sans-serif;'
        'color:#1a1a1a;max-width:560px;margin:auto;padding:16px">'
        f'<h2 style="color:#1d3fbf;margin-top:0">{titre}</h2>'
        f"<p>{salutation}</p>{corps}"
        f'<table style="border-collapse:collapse;margin:12px 0">{tableau}</table>'
        f"<p>{conclusion}</p>"
        f'<hr style="border:none;border-top:1px solid #ddd"><p style="color:#777;font-size:12px">'
        f"{escape(_PIED)}</p></body></html>"
    )


def _details(ctx: Contexte, s: dict) -> list[tuple[str, str]]:
    return [
        ("Module", s.get("module_libelle") or "—"),
        ("Date", _date_locale(ctx, s["debut"])),
        ("Salle", s.get("salle") or "—"),
        ("Professeur", s.get("professeur_nom") or "—"),
    ]


def message_absence(ctx: Contexte, uid: str, utilisateur: dict, s: dict) -> MessageEmail | None:
    """Email « absence enregistrée », ou None sans adresse email."""
    email = (utilisateur.get("email") or "").strip()
    if not email:
        return None
    prenom = utilisateur.get("prenom") or ""
    details = _details(ctx, s)
    module = s.get("module_libelle") or "votre séance"
    conclusion = ("Si vous pensez qu'il s'agit d'une erreur ou si vous avez un justificatif, "
                  "déposez une réclamation depuis l'application SmartAttendance.")
    texte = (
        f"Bonjour {prenom},\n\n"
        "Une absence a été enregistrée pour la séance suivante :\n\n"
        + "".join(f"  {k} : {v}\n" for k, v in details)
        + f"\n{conclusion}\n\n-- \n{_PIED}\n"
    )
    html = _html(
        "Absence enregistrée",
        f"Bonjour {escape(prenom)},",
        ["Une absence a été enregistrée pour la séance suivante :"],
        [(escape(k), escape(v)) for k, v in details],
        escape(conclusion),
    )
    return MessageEmail(destinataire=email, sujet=f"Absence enregistrée · {module}",
                        texte=texte, html=html, uid=uid)


def message_seuil(ctx: Contexte, uid: str, utilisateur: dict, s: dict, seuil: int) -> MessageEmail | None:
    """Email « seuil d'absences atteint » pour le module de la séance."""
    email = (utilisateur.get("email") or "").strip()
    if not email:
        return None
    prenom = utilisateur.get("prenom") or ""
    module = s.get("module_libelle") or "ce module"
    alerte = (f"Vous avez atteint {seuil} absences non justifiées en {module}, "
              "le seuil fixé par l'établissement.")
    conclusion = ("Rapprochez-vous de la scolarité et, si vous avez des justificatifs, "
                  "déposez-les depuis l'application SmartAttendance.")
    details = [("Module", module), ("Absences non justifiées", str(seuil)),
               ("Dernière absence", _date_locale(ctx, s["debut"]))]
    texte = (
        f"Bonjour {prenom},\n\n{alerte}\n\n"
        + "".join(f"  {k} : {v}\n" for k, v in details)
        + f"\n{conclusion}\n\n-- \n{_PIED}\n"
    )
    html = _html(
        "Seuil d'absences atteint",
        f"Bonjour {escape(prenom)},",
        [escape(alerte)],
        [(escape(k), escape(v)) for k, v in details],
        escape(conclusion),
    )
    return MessageEmail(destinataire=email, sujet=f"Seuil d'absences atteint · {module}",
                        texte=texte, html=html, uid=uid)
