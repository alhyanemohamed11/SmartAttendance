# SmartAttendance — Backend FastAPI

Socle de l'API décrite dans `../CONTRAT_API.md` et `../CONTRAT_FIRESTORE.md`.

**Déjà en place (P2) :**
- les **51 opérations** de `CONTRAT_API.md` §3, avec leurs schémas Pydantic
  (entrées et sorties) et le **contrôle des rôles** sur chaque route ;
- `GET /health`, `POST /api/session` et `GET /api/me` fonctionnels ;
- vérification du jeton Firebase, contrôle du compte (actif, profil) ;
- format d'erreur uniforme `{code, message}` (validation, 404, 500 compris) ;
- pagination `limit` (défaut 100, max 500) / `offset` sur toutes les listes ;
- routes IA : contrôle du nombre, de la taille (413) et du type (415) des
  fichiers, consentement (422) ; répondent 503 `service_ia_indisponible`
  tant que le moteur IA n'est pas branché ;
- CORS, journalisation des requêtes (sans jeton ni corps), `/docs` désactivable.

**À brancher (P3) :** la logique métier, dans des *services* (voir
« Brancher un service » plus bas). Tant qu'un service n'est pas branché, ses
routes répondent **501 `non_implemente`**.

> `501 non_implemente` est un code **temporaire**, absent de
> `CONTRAT_API.md` : il disparaît quand tous les services sont branchés.

## Installation

Python 3.11 ou plus récent.

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements-dev.txt
cp .env.example .env
```

## Lancer en local (sans Firebase)

Le fichier `.env` d'exemple utilise `AUTH_MODE=dev` et `DATA_BACKEND=memoire` :
pas besoin de projet Firebase.

```bash
uvicorn app.main:create_app --factory --reload --port 8000
```

- Documentation interactive : http://localhost:8000/docs
- En mode `dev`, le jeton est `dev:<uid>`. Comptes de démonstration :
  `a1` (admin), `p1` (professeur), `e1` (étudiante), `x1` (compte désactivé).

```bash
curl -X POST http://localhost:8000/api/session -H "Authorization: Bearer dev:e1"
```

Pour que l'émulateur Android ou un téléphone joigne le serveur, ajoutez
`--host 0.0.0.0` (le mobile utilise `http://10.0.2.2:8000` par défaut).

> Le mobile en `USE_MOCK=false` envoie de vrais jetons Firebase : il faut
> alors le mode Firebase ci-dessous.

## Mode Firebase (réel)

1. Console Firebase → Paramètres du projet → Comptes de service → générer une
   clé privée (JSON). **Ne jamais la versionner** (le `.gitignore` racine
   ignore déjà `*firebase*adminsdk*.json`).
2. Dans `.env` :
   ```
   AUTH_MODE=firebase
   DATA_BACKEND=firestore
   FIREBASE_CREDENTIALS=/chemin/vers/projet-firebase-adminsdk.json
   ```
3. Chaque compte Firebase Auth doit avoir son document `utilisateurs/{uid}`
   (sinon 403 `profil_introuvable`).

En production (`APP_ENV=production`), les modes `dev` et `memoire` sont
refusés au démarrage.

## Tests

```bash
pytest
```

## Brancher un service (P3)

Chaque route valide l'entrée, vérifie le rôle puis appelle un service avec
le **demandeur** (profil authentifié). Les signatures attendues sont dans
`app/services/interfaces.py` (un `Protocol` par domaine : `ReferentielService`,
`SeancesService`, `AbsencesService`…).

1. Écrire la classe, par exemple `app/services/referentiel.py` :

   ```python
   from app.errors import ApiError
   from app.schemas.referentiel import FiliereCreate, FiliereOut

   class FirestoreReferentiel:
       def __init__(self, db):
           self._db = db

       def creer_filiere(self, demandeur, donnees: FiliereCreate) -> FiliereOut:
           ref = self._db.collection("filieres").document(donnees.code.lower())
           if ref.get().exists:
               raise ApiError(409, "code_existant", "Ce code existe déjà.")
           ...
   ```

2. La brancher dans `create_app` (`app/main.py`) :
   `app.state.services.referentiel = FirestoreReferentiel(db)`.

Règles à respecter dans les services :
- lever `ApiError(status, code, message)` avec les codes de `CONTRAT_API.md` §1.1 ;
- appliquer les droits fins : un professeur n'accède qu'à **ses** séances, un
  étudiant qu'à **ses** données (le rôle, lui, est déjà vérifié par la route) ;
- renvoyer des dates avec fuseau (UTC) ;
- respecter `pagination.limit` et `pagination.offset`.

Garanties déjà assurées par les routes, quel que soit le service :
- une réponse contenant un champ hors contrat (ex. un embedding) est
  **bloquée** (500) au lieu d'être envoyée ;
- `POST /api/absences/valider` refuse `a_verifier` / `non_reconnu`
  (422 `statut_non_final`) avant d'appeler le service ;
- un étudiant ne reçoit jamais le bloc `etudiant` d'une absence ;
- `mot_de_passe_temporaire` n'apparaît que s'il a été généré.

## Tests de conformité au contrat

`tests/test_contrat.py` **lit `CONTRAT_API.md`** et vérifie que chaque route
existe, qu'aucune route n'est hors contrat, et que chaque rôle est accepté
ou refusé (403) exactement comme prévu. Si le contrat change, ce test indique
les routes à mettre à jour.

## Structure

```
app/
  main.py            create_app() : configuration, CORS, journalisation, routeurs
  config.py          variables d'environnement (.env)
  errors.py          ApiError et gestionnaires {code, message}
  deps.py            utilisateur_courant, exiger_roles(...)
  firebase.py        initialisation du Firebase Admin SDK
  auth/tokens.py     vérification des jetons (Firebase ou dev)
  repositories/      accès aux données (Firestore ou mémoire)
  schemas/           schémas Pydantic des réponses
  routers/           routes HTTP (une par section du contrat)
  services/          interfaces des services métier (P3) et registre
tests/               pytest (sans réseau ni Firebase)
```

## Ajouter une route protégée

```python
from typing import Annotated
from fastapi import APIRouter, Depends
from app.deps import exiger_roles
from app.errors import ApiError
from app.repositories.profils import Profil
from app.schemas.communs import Role

router = APIRouter(prefix="/api", tags=["référentiel"])

@router.post("/filieres", status_code=201)
def creer_filiere(admin: Annotated[Profil, Depends(exiger_roles(Role.admin))]):
    ...
    raise ApiError(409, "code_existant", "Ce code existe déjà.")
```
