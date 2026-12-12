"""Comptes d'authentification (Firebase Authentication).

Le mot de passe n'est jamais stocké par l'application (CONTRAT_FIRESTORE.md
§1) : seul Firebase Auth le connaît.
"""

import uuid
from typing import Any, Protocol


class EmailExistant(Exception):
    """Un compte utilise déjà cet email."""


class Comptes(Protocol):
    def creer(self, *, email: str, mot_de_passe: str, nom_affiche: str, actif: bool) -> str:
        """Crée le compte et renvoie son UID (`EmailExistant` si déjà pris)."""
        ...
    def definir_role(self, uid: str, role: str) -> None:
        """Copie le rôle en *custom claim* `role`."""
        ...
    def activer(self, uid: str, actif: bool) -> None: ...
    def supprimer(self, uid: str) -> None:
        """Annule une création dont le profil n'a pas pu être écrit."""
        ...


class MemoireComptes:
    """Mode local : l'UID est généré, la connexion se fait avec `dev:<uid>`."""

    def __init__(self, donnees: dict[str, dict[str, dict[str, Any]]]) -> None:
        self._d = donnees
        self.roles: dict[str, str] = {}
        self.desactives: set[str] = set()

    def creer(self, *, email, mot_de_passe, nom_affiche, actif):
        email = email.lower()
        if any(u.get("email", "").lower() == email for u in self._d.get("utilisateurs", {}).values()):
            raise EmailExistant(email)
        uid = "u" + uuid.uuid4().hex[:12]
        if not actif:
            self.desactives.add(uid)
        return uid

    def definir_role(self, uid, role):
        self.roles[uid] = role

    def activer(self, uid, actif):
        (self.desactives.discard if actif else self.desactives.add)(uid)

    def supprimer(self, uid):
        self.roles.pop(uid, None)
        self.desactives.discard(uid)


class FirebaseComptes:
    def __init__(self, app: Any = None) -> None:
        self._app = app

    def creer(self, *, email, mot_de_passe, nom_affiche, actif):
        from firebase_admin import auth

        try:
            user = auth.create_user(email=email, password=mot_de_passe, display_name=nom_affiche,
                                    disabled=not actif, app=self._app)
        except auth.EmailAlreadyExistsError as e:
            raise EmailExistant(email) from e
        return user.uid

    def definir_role(self, uid, role):
        from firebase_admin import auth

        auth.set_custom_user_claims(uid, {"role": role}, app=self._app)

    def activer(self, uid, actif):
        from firebase_admin import auth

        try:
            auth.update_user(uid, disabled=not actif, app=self._app)
        except auth.UserNotFoundError:
            # Profil sans compte Auth (données importées) : rien à désactiver.
            pass

    def supprimer(self, uid):
        from firebase_admin import auth

        try:
            auth.delete_user(uid, app=self._app)
        except auth.UserNotFoundError:
            pass
