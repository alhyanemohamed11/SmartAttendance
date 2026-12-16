"""Conformité au contrat : lit `CONTRAT_API.md` (§3) et vérifie que chaque
route existe, avec exactement les rôles prévus.

Si le contrat change (validé par l'équipe), ce test signale les routes à
ajouter ou à corriger.
"""

import re
from pathlib import Path

import pytest

from .conftest import bearer

CONTRAT = Path(__file__).resolve().parents[2] / "CONTRAT_API.md"
UID_PAR_ROLE = {"A": "a1", "P": "p1", "E": "e1"}


def _routes_du_contrat() -> list[tuple[str, str, frozenset[str]]]:
    """(méthode, chemin, rôles) pour chaque ligne des tableaux du §3."""
    texte = CONTRAT.read_text(encoding="utf-8")
    section = texte.split("## 3. Routes", 1)[1].split("## 4.", 1)[0]
    routes, precedents = [], frozenset()
    for ligne in section.splitlines():
        cellules = [c.strip() for c in ligne.strip().strip("|").split("|")]
        if len(cellules) < 3 or not cellules[1].strip("`").startswith("/"):
            continue
        methodes = [m.strip() for m in cellules[0].split("/")]
        chemin = cellules[1].strip("`").split("?", 1)[0]
        texte_roles = cellules[2]
        if texte_roles == "idem":
            roles = precedents
        elif texte_roles.lower() == "public":
            roles = frozenset()
        else:
            roles = frozenset(re.findall(r"\b([APE])\b", texte_roles))
        precedents = roles
        routes += [(m, chemin, roles) for m in methodes]
    return routes


ROUTES = _routes_du_contrat() if CONTRAT.exists() else []
pytestmark = pytest.mark.skipif(not CONTRAT.exists(), reason="CONTRAT_API.md introuvable")


def _id(r):
    return f"{r[0]} {r[1]}"


def test_le_contrat_est_lu():
    assert len(ROUTES) >= 45
    assert ("GET", "/health", frozenset()) in ROUTES
    assert ("POST", "/api/absences/valider", frozenset({"P"})) in ROUTES


def _exposees(app) -> set[tuple[str, str]]:
    """Routes publiées dans le schéma OpenAPI (indépendant de la version de
    FastAPI et de l'imbrication des routeurs)."""
    return {
        (methode.upper(), chemin)
        for chemin, operations in app.openapi()["paths"].items()
        for methode in operations
    }


def test_toutes_les_routes_du_contrat_existent(app):
    exposees = _exposees(app)
    manquantes = [f"{m} {p}" for m, p, _ in ROUTES if (m, p) not in exposees]
    assert not manquantes, f"Routes du contrat absentes : {manquantes}"


def test_aucune_route_hors_contrat(app):
    prevues = {(m, p) for m, p, _ in ROUTES}
    en_trop = [f"{m} {p}" for m, p in _exposees(app) if (m, p) not in prevues]
    assert not en_trop, f"Routes absentes du contrat : {en_trop}"


def _appeler(client, methode: str, chemin: str, headers: dict):
    url = chemin.replace("{id}", "x1")
    return client.request(methode, url, headers=headers)


@pytest.mark.parametrize("route", [r for r in ROUTES if r[2]], ids=_id)
def test_roles_de_chaque_route(client, route):
    methode, chemin, roles = route
    for lettre, uid in UID_PAR_ROLE.items():
        r = _appeler(client, methode, chemin, bearer(uid))
        if lettre in roles:
            # Rôle autorisé : la requête passe le contrôle d'accès (elle peut
            # ensuite échouer en validation 422, en 501 ou en 503).
            assert r.status_code not in (401, 403), (lettre, r.status_code, r.text)
        else:
            assert r.status_code == 403, (lettre, r.status_code, r.text)
            assert r.json()["code"] == "acces_refuse"


@pytest.mark.parametrize("route", [r for r in ROUTES if r[2]], ids=_id)
def test_chaque_route_exige_un_jeton(client, route):
    methode, chemin, _ = route
    r = _appeler(client, methode, chemin, {})
    assert r.status_code == 401
    assert r.json()["code"] == "non_authentifie"
