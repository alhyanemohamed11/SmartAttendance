"""FirestoreDepot avec un faux client Firestore (sans réseau), puis un
parcours métier complet sur ce dépôt."""

import copy

import pytest
from fastapi.testclient import TestClient
from google.api_core.exceptions import AlreadyExists

from app.auth.tokens import DevTokenVerifier
from app.main import create_app
from app.repositories.comptes import MemoireComptes
from app.repositories.demo import donnees_demo
from app.repositories.depot import DocumentExistant, FirestoreDepot, Lot
from app.repositories.profils import FirestoreProfilRepository
from app.services.metier import Contexte, services_metier

from .conftest import MAINTENANT, bearer


class _Snap:
    def __init__(self, id, data, champs=None):
        self.id = id
        self._data = data
        self._champs = champs

    @property
    def exists(self):
        return self._data is not None

    def to_dict(self):
        if self._data is None:
            return None
        if self._champs is None:
            return copy.deepcopy(self._data)
        return {k: copy.deepcopy(self._data[k]) for k in self._champs if k in self._data}


class _Doc:
    def __init__(self, db, col, id):
        self._db, self._col, self.id = db, col, id

    def get(self, field_paths=None):
        self._db.lectures.append((self._col, self.id, field_paths))
        return _Snap(self.id, self._db.data.get(self._col, {}).get(self.id), field_paths)


class _Requete:
    def __init__(self, db, col, filtres=(), champs=None):
        self._db, self._col, self._filtres, self._champs = db, col, list(filtres), champs

    def where(self, *, filter):
        assert filter.op_string == "=="
        return _Requete(self._db, self._col, [*self._filtres, filter], self._champs)

    def select(self, champs):
        return _Requete(self._db, self._col, self._filtres, list(champs))

    def document(self, id=None):
        self._db.compteur += 1
        return _Doc(self._db, self._col, id or f"auto{self._db.compteur}")

    def stream(self):
        self._db.lectures.append((self._col, None, self._champs))
        for id, d in list(self._db.data.get(self._col, {}).items()):
            if all(d.get(f.field_path) == f.value for f in self._filtres):
                yield _Snap(id, d, self._champs)


class _Batch:
    def __init__(self, db):
        self._db, self._ops = db, []

    def create(self, ref, d):
        self._ops.append(("create", ref, d))

    def set(self, ref, d):
        self._ops.append(("set", ref, d))

    def update(self, ref, d):
        self._ops.append(("update", ref, d))

    def delete(self, ref):
        self._ops.append(("delete", ref, None))

    def commit(self):
        for op, ref, _ in self._ops:
            if op == "create" and ref.id in self._db.data.get(ref._col, {}):
                raise AlreadyExists("exists")
        for op, ref, d in self._ops:
            col = self._db.data.setdefault(ref._col, {})
            if op in ("create", "set"):
                col[ref.id] = copy.deepcopy(d)
            elif op == "update":
                col[ref.id].update(copy.deepcopy(d))
            else:
                col.pop(ref.id, None)
        self._db.commits += 1


class FauxFirestore:
    def __init__(self, data):
        self.data, self.lectures, self.compteur, self.commits = data, [], 0, 0

    def collection(self, nom):
        return _Requete(self, nom)

    def batch(self):
        return _Batch(self)


@pytest.fixture
def db():
    return FauxFirestore(donnees_demo(MAINTENANT))


def test_lire_lister_et_champs(db):
    depot = FirestoreDepot(db)
    assert depot.lire("utilisateurs", "a1")["nom"] == "Berrada"
    assert depot.lire("utilisateurs", "zzz") is None
    assert depot.lire("etudiants", "e1", champs=["matricule"]) == {"matricule": "SIT24-001"}
    profs = depot.lister("utilisateurs", champs=[], role="professeur", actif=True)
    assert sorted(id for id, d in profs) == ["p1", "p2", "p3"] and all(d == {} for _, d in profs)


def test_lot_atomique(db):
    depot = FirestoreDepot(db)
    lot = Lot()
    lot.ecrire("filieres", "x", {"code": "X"})
    lot.creer("filieres", "sit", {"code": "SIT"})  # existe déjà
    with pytest.raises(DocumentExistant):
        depot.appliquer(lot)
    assert depot.lire("filieres", "x") is None  # rien n'a été écrit


def test_parcours_complet_sur_firestore(db):
    ctx = Contexte(depot=FirestoreDepot(db), comptes=MemoireComptes(db.data), horloge=lambda: MAINTENANT,
                   parametres_defaut={"seuil_bas": 0.9, "seuil_haut": 1.1, "voix_seuil_present": 0.75,
                                      "voix_seuil_verifier": 0.55, "poids_visage": 0.6, "poids_voix": 0.4,
                                      "seuil_absences": 4})
    from app.config import AuthMode, DataBackend, Settings

    settings = Settings(_env_file=None, auth_mode=AuthMode.dev, data_backend=DataBackend.memoire)
    app = create_app(settings, token_verifier=DevTokenVerifier(), profils=FirestoreProfilRepository(db),
                     services=services_metier(ctx))
    c = TestClient(app)
    seance = "20261209-sit201-sit2-g1"
    appel = c.get(f"/api/seances/{seance}/appel", headers=bearer("p1")).json()
    statuts = [{"etudiant_id": e["id"], "statut": "absent" if e["id"] == "e1" else "present"}
               for e in appel["etudiants"]]
    r = c.post("/api/absences/valider", headers=bearer("p1"),
               json={"seance_id": seance, "mode": "manuel", "statuts": statuts})
    assert r.status_code == 200, r.text
    assert db.data["absences"][f"{seance}__e1"]["statut"] == "non_justifiee"
    assert db.data["seances"][seance]["statut"] == "validee"
    r = c.post("/api/absences/valider", headers=bearer("p1"),
               json={"seance_id": seance, "mode": "manuel", "statuts": statuts})
    assert r.status_code == 409 and r.json()["code"] == "seance_deja_validee"

    r = c.post("/api/reclamations", headers=bearer("e1"),
               json={"absence_id": f"{seance}__e1", "motif": "maladie", "description": "Malade ce jour."})
    assert r.status_code == 201, r.text
    # Aucun embedding n'a été lu par les services.
    lectures = [champs for col, _, champs in db.lectures if col in ("etudiants", "empreintes_voix")]
    assert lectures
    assert all(champs is not None and not any(c.startswith("embedding") for c in champs) for champs in lectures)
