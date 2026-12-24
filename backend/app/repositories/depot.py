"""Accès aux collections du contrat Firestore (CONTRAT_FIRESTORE.md §2).

Les services métier n'utilisent que cette interface : la même logique tourne
sur Firestore (`DATA_BACKEND=firestore`) et sur les données de démonstration
en mémoire (`DATA_BACKEND=memoire`, tests et démo sans Firebase).

- `lister` ne filtre que par égalité ; les plages de dates et les tris sont
  faits par les services.
- `champs` limite les champs lus : les services ne lisent jamais les champs
  SERVEUR UNIQUEMENT (embeddings).
- `lot()` regroupe des écritures appliquées ensemble ou pas du tout
  (batch Firestore). `creer` y échoue si le document existe déjà, ce qui
  garantit les identifiants déterministes (absence unique, une réclamation
  par absence…).
"""

import copy
import threading
import uuid
from contextlib import nullcontext
from dataclasses import dataclass, field
from typing import Any, ContextManager, Iterable, Protocol

Document = dict[str, Any]


class DocumentExistant(Exception):
    """`creer` sur un identifiant déjà utilisé."""

    def __init__(self, collection: str, id: str) -> None:
        super().__init__(f"{collection}/{id} existe déjà")
        self.collection = collection
        self.id = id


@dataclass
class Lot:
    """Écritures à appliquer ensemble (voir `Depot.appliquer`)."""

    operations: list[tuple[str, str, str, Document | None]] = field(default_factory=list)

    def creer(self, collection: str, id: str, donnees: Document) -> None:
        self.operations.append(("creer", collection, id, donnees))

    def ecrire(self, collection: str, id: str, donnees: Document) -> None:
        self.operations.append(("ecrire", collection, id, donnees))

    def maj(self, collection: str, id: str, champs: Document) -> None:
        self.operations.append(("maj", collection, id, champs))

    def supprimer(self, collection: str, id: str) -> None:
        self.operations.append(("supprimer", collection, id, None))


class Depot(Protocol):
    def atomique(self, operation) -> None: ...
    def lire(self, collection: str, id: str, champs: Iterable[str] | None = None) -> Document | None: ...
    def lister(self, collection: str, champs: Iterable[str] | None = None,
               **egal: Any) -> list[tuple[str, Document]]: ...
    def nouvel_id(self, collection: str) -> str: ...
    def appliquer(self, lot: Lot) -> None:
        """Applique toutes les écritures, ou aucune (`DocumentExistant`)."""
        ...
    def verrou(self) -> ContextManager[Any]:
        """Sérialise une suite lecture → contrôle → écriture."""
        ...


def _champ(doc, chemin):
    for cle in chemin.split("."):
        if not isinstance(doc, dict):
            return None
        doc = doc.get(cle)
    return doc


def _filtrer(doc: Document, champs: Iterable[str] | None) -> Document:
    if champs is None:
        return copy.deepcopy(doc)
    return {k: copy.deepcopy(doc[k]) for k in champs if k in doc}


class MemoireDepot:
    """Collections en mémoire : `{collection: {id: document}}`.

    Partage le même dictionnaire que `MemoireProfilRepository`, pour que les
    comptes créés par l'API puissent se connecter (`dev:<uid>`).
    """

    def __init__(self, donnees: dict[str, dict[str, Document]]) -> None:
        self._d = donnees
        self._verrou = threading.RLock()

    def lire(self, collection, id, champs=None):
        with self._verrou:
            doc = self._d.get(collection, {}).get(id)
            return None if doc is None else _filtrer(doc, champs)

    def lister(self, collection, champs=None, **egal):
        with self._verrou:
            return [
                (id, _filtrer(doc, champs))
                for id, doc in self._d.get(collection, {}).items()
                if all(_champ(doc, k) == v for k, v in egal.items())
            ]

    def nouvel_id(self, collection):
        return uuid.uuid4().hex[:20]

    def appliquer(self, lot):
        with self._verrou:
            # Contrôle d'abord : rien n'est écrit si un `creer` échoue.
            vus: set[tuple[str, str]] = set()
            for op, col, id, _ in lot.operations:
                if op == "creer":
                    if id in self._d.get(col, {}) or (col, id) in vus:
                        raise DocumentExistant(col, id)
                    vus.add((col, id))
            for op, col, id, donnees in lot.operations:
                coll = self._d.setdefault(col, {})
                if op in ("creer", "ecrire"):
                    coll[id] = copy.deepcopy(donnees)
                elif op == "maj":
                    if id not in coll:
                        raise KeyError(f"{col}/{id} introuvable")
                    coll[id] = {**coll[id], **copy.deepcopy(donnees)}
                else:
                    coll.pop(id, None)

    def verrou(self):
        return self._verrou

    def atomique(self, operation) -> None:
        with self.verrou():
            operation(self)


class FirestoreDepot:
    """Firestore via le Firebase Admin SDK."""

    def __init__(self, client: Any) -> None:
        self._db = client
        self._transaction = None

    def atomique(self, operation) -> None:
        from google.cloud.firestore_v1 import transactional

        @transactional
        def executer(transaction):
            vue = FirestoreDepot(self._db)
            vue._transaction = transaction
            operation(vue)

        executer(self._db.transaction())

    def lire(self, collection, id, champs=None):
        ref = self._db.collection(collection).document(id)
        options = {} if self._transaction is None else {"transaction": self._transaction}
        if champs is not None:
            options["field_paths"] = list(champs)
        snap = ref.get(**options)
        return (snap.to_dict() or {}) if snap.exists else None

    def lister(self, collection, champs=None, **egal):
        from google.cloud.firestore_v1.base_query import FieldFilter

        requete = self._db.collection(collection)
        for k, v in egal.items():
            requete = requete.where(filter=FieldFilter(k, "==", v))
        if champs is not None:
            requete = requete.select(list(champs))
        options = {} if self._transaction is None else {"transaction": self._transaction}
        return [(snap.id, snap.to_dict() or {}) for snap in requete.stream(**options)]

    def nouvel_id(self, collection):
        return self._db.collection(collection).document().id

    def appliquer(self, lot):
        from google.api_core.exceptions import AlreadyExists

        batch = self._transaction if self._transaction is not None else self._db.batch()
        for op, col, id, donnees in lot.operations:
            ref = self._db.collection(col).document(id)
            if op == "creer":
                batch.create(ref, donnees)
            elif op == "ecrire":
                batch.set(ref, donnees)
            elif op == "maj":
                batch.update(ref, donnees)
            else:
                batch.delete(ref)
        try:
            if self._transaction is None:
                batch.commit()
        except AlreadyExists as e:
            # Firestore ne dit pas lequel : on renvoie le premier `creer`.
            col, id = next((c, i) for o, c, i, _ in lot.operations if o == "creer")
            raise DocumentExistant(col, id) from e

    def verrou(self):
        # Les identifiants déterministes + `create` protègent l'intégrité ;
        # pas de verrou global entre plusieurs instances du serveur.
        return nullcontext()
