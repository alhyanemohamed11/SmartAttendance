# SmartAttendance — Backend FastAPI

Socle de l'API décrite dans `../CONTRAT_API.md` et `../CONTRAT_FIRESTORE.md`.

**Déjà en place :**
- `GET /health`, `POST /api/session` et `GET /api/me` ;
- vérification du jeton Firebase, contrôle du compte (actif, profil) et des rôles ;
- format d'erreur uniforme `{code, message}` (validation, 404, 500 compris) ;
- CORS, journalisation des requêtes (sans jeton ni corps), `/docs` désactivable.

Les routes métier (référentiel, séances, appel, absences, réclamations…)
s'ajoutent dans `app/routers/` en suivant le même modèle.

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
  routers/           routes HTTP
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
