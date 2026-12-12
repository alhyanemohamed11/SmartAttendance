"""FirestoreProfilRepository avec un faux client Firestore (sans réseau)."""

from app.repositories.profils import FirestoreProfilRepository, donnees_demo
from app.schemas.communs import Role


class _Snap:
    def __init__(self, data):
        self._data = data

    @property
    def exists(self):
        return self._data is not None

    def to_dict(self):
        return None if self._data is None else dict(self._data)


class _Doc:
    def __init__(self, client, collection, doc_id):
        self._c, self._col, self._id = client, collection, doc_id

    def get(self, field_paths=None):
        self._c.lectures.append((self._col, self._id, field_paths))
        return _Snap(self._c.data.get(self._col, {}).get(self._id))


class _Collection:
    def __init__(self, client, name):
        self._c, self._name = client, name

    def document(self, doc_id):
        return _Doc(self._c, self._name, doc_id)


class FauxFirestore:
    def __init__(self, data):
        self.data = data
        self.lectures = []

    def collection(self, name):
        return _Collection(self, name)


def test_profil_etudiant_complet():
    data = donnees_demo()
    data["empreintes_voix"]["e1"] = {"embedding": [0.1] * 192}
    db = FauxFirestore(data)
    p = FirestoreProfilRepository(db).profil("e1")

    assert p.role is Role.etudiant
    assert p.detail == "SIT2 – G1 · SIT24-001"
    assert p.enrole_visage is True and p.enrole_voix is True
    # L'empreinte vocale est testée sans charger l'embedding.
    assert ("empreintes_voix", "e1", []) in db.lectures


def test_professeur_ne_lit_que_utilisateurs():
    db = FauxFirestore(donnees_demo())
    p = FirestoreProfilRepository(db).profil("p1")
    assert p.role is Role.professeur
    assert [l[0] for l in db.lectures] == ["utilisateurs"]


def test_utilisateur_absent():
    assert FirestoreProfilRepository(FauxFirestore(donnees_demo())).profil("zz") is None
