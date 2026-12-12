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

**Services métier (P3) :** branchés sur toutes les routes hors IA
(référentiel, comptes, séances, appel et validation, absences, accueil
étudiant, réclamations, notifications, tableau de bord, paramètres). Ils
tournent sur Firestore (`DATA_BACKEND=firestore`) ou sur des données de
démonstration en mémoire (`DATA_BACKEND=memoire`). Détails dans
« Services métier (P3) » plus bas.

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
  `a1` et `a2` (admins), `p1`, `p2`, `p3` (professeurs), `e1` à `e30`
  (étudiants, `e23` désactivé), `x1` (professeur désactivé).
- Les données de démonstration sont recréées **à chaque démarrage**, autour
  de la date du jour : les jours passés sont déjà validés (avec absences,
  réclamations, notifications), aujourd'hui et les jours suivants restent à
  faire. Un compte créé par l'API se connecte avec `dev:<uid renvoyé>`.

```bash
curl -X POST http://localhost:8000/api/session -H "Authorization: Bearer dev:e1"
```

Pour que l'émulateur Android ou un téléphone joigne le serveur, ajoutez
`--host 0.0.0.0` (le mobile utilise `http://10.0.2.2:8000` par défaut).

> Le mobile en `USE_MOCK=false` envoie de vrais jetons Firebase : il faut
> alors le mode Firebase ci-dessous.

## Mode Firebase (réel ou émulateurs)

Guide complet : `../docs/SETUP_FIREBASE.md` (projet réel, ou émulateurs
locaux sans compte Google).

1. Dans `.env` :
   ```
   AUTH_MODE=firebase
   DATA_BACKEND=firestore
   FIREBASE_CREDENTIALS=/chemin/vers/projet-firebase-adminsdk.json
   ```
   ou, avec les émulateurs, `FIREBASE_CREDENTIALS=` vide et
   `FIRESTORE_EMULATOR_HOST=127.0.0.1:8085`,
   `FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099`.
2. Données de démonstration : `python -m scripts.seed --mot-de-passe '…'`.
3. Chaque compte Firebase Auth doit avoir son document `utilisateurs/{uid}`
   (sinon 403 `profil_introuvable`) : créer les comptes par l'API, pas dans
   la console.

La clé du compte de service ne doit **jamais** être versionnée (le
`.gitignore` racine ignore `*firebase*adminsdk*.json`). En production
(`APP_ENV=production`), les modes `dev` et `memoire` ainsi que les émulateurs
sont refusés au démarrage.

## Tests

```bash
pytest
```

## Services métier (P3)

Chaque route valide l'entrée, vérifie le rôle puis appelle un service avec
le **demandeur** (profil authentifié). Les signatures sont dans
`app/services/interfaces.py`, les implémentations dans `app/services/metier/`.

Les services n'accèdent aux données qu'à travers un **dépôt**
(`app/repositories/depot.py`) :

| | `MemoireDepot` | `FirestoreDepot` |
|---|---|---|
| Utilisé par | `DATA_BACKEND=memoire`, tests | `DATA_BACKEND=firestore` |
| Comptes | `MemoireComptes` (UID généré) | `FirebaseComptes` (Firebase Auth) |

Écritures groupées (`Lot`) : appliquées toutes ou aucune (batch Firestore).
Les identifiants déterministes du contrat (`absences/{seance}__{etudiant}`,
`reclamations/{absence_id}`, `affectations/{p}__{m}__{g}`, `filieres/{slug}`…)
sont créés avec `create` : un doublon est impossible, même en cas de double clic.

Règles appliquées (CONTRAT_API.md §2 et CONTRAT_FIRESTORE.md §5) :
- **droits fins** : un professeur ne voit que ses séances, absences,
  affectations et les étudiants de ses groupes ; un étudiant que les séances de
  son groupe et ses propres absences, réclamations et notifications (403
  `acces_refuse` sinon ; une notification d'un autre est 404) ;
- **séance** : affectation obligatoire (409 `affectation_inexistante`), durée
  ≤ 6 h et même jour métier (422), pas de chevauchement pour le professeur ni
  le groupe (409 `conflit_horaire`), plus modifiable une fois validée (409) ;
- **appel** : le brouillon se fusionne (une proposition partielle de l'IA
  n'efface pas le reste) ; la validation exige exactement les étudiants
  actifs du groupe (422 `appel_incomplet` / `etudiant_hors_groupe`), crée les
  absences, notifie chaque absent (et envoie un rappel quand le seuil
  d'absences d'un module est atteint) et journalise, en un seul lot ;
- **réclamation** : seulement sur sa propre absence `non_justifiee`, une seule
  par absence ; acceptée → absence `justifiee`, refusée → `non_justifiee` ;
  admins puis étudiant notifiés ;
- **comptes** : email et matricule uniques (409), mot de passe temporaire
  généré si absent (jamais stocké), suppression = désactivation (aussi dans
  Firebase Auth), un admin ne peut pas se désactiver lui-même ;
- **référentiel** : codes uniques et immuables, suppression refusée si la
  donnée est utilisée (409 `ressource_referencee`) ;
- **journal** : comptes, référentiel, validation d'appel, réclamations
  traitées, paramètres ;
- **biométrie** : les services ne lisent jamais les champs `embedding*`
  (lectures limitées aux champs utiles, vérifié par les tests).

Choix de calcul (non précisés par le contrat) :
- une absence **justifiée** ne compte plus dans l'assiduité, la série et les
  statistiques par module ;
- sans séance validée, le taux d'un groupe et le taux global valent 1 ; un jour
  sans séance validée vaut 0 dans `taux_semaine` (lundi → samedi) ;
- seuils par défaut lus dans `.env` (`SEUIL_BAS`… `SEUIL_ABSENCES`) tant que
  l'admin ne les a pas enregistrés.

Garanties déjà assurées par les routes, quel que soit le service :
- une réponse contenant un champ hors contrat (ex. un embedding) est
  **bloquée** (500) au lieu d'être envoyée ;
- `POST /api/absences/valider` refuse `a_verifier` / `non_reconnu`
  (422 `statut_non_final`) avant d'appeler le service ;
- un étudiant ne reçoit jamais le bloc `etudiant` d'une absence ;
- `mot_de_passe_temporaire` n'apparaît que s'il a été généré.

Limite connue : en mode Firestore, il n'y a pas de verrou global entre
plusieurs instances du serveur (les doublons restent impossibles grâce aux
identifiants déterministes ; deux créations de séance simultanées sur le même
créneau pourraient passer). Une instance unique suffit pour ce projet.

## Tests de conformité au contrat

`tests/test_contrat.py` **lit `CONTRAT_API.md`** et vérifie que chaque route
existe, qu'aucune route n'est hors contrat, et que chaque rôle est accepté
ou refusé (403) exactement comme prévu. Si le contrat change, ce test indique
les routes à mettre à jour.

`tests/test_emulateurs.py` vérifie les règles Firestore, le script de
données et l'API en mode Firebase sur les émulateurs (ignoré sans eux, voir
`docs/SETUP_FIREBASE.md`).

`tests/test_metier.py` teste les règles métier de bout en bout (horloge figée
au mercredi 9 décembre 2026) ; `tests/test_firestore_depot.py` rejoue un
parcours sur un faux client Firestore.

## Structure

```
app/
  main.py            create_app() : configuration, CORS, journalisation, routeurs
  config.py          variables d'environnement (.env)
  errors.py          ApiError et gestionnaires {code, message}
  deps.py            utilisateur_courant, exiger_roles(...)
  firebase.py        initialisation du Firebase Admin SDK
  auth/tokens.py     vérification des jetons (Firebase ou dev)
  repositories/      accès aux données : depot.py (Firestore ou mémoire),
                     comptes.py (Firebase Auth), profils.py, demo.py
  schemas/           schémas Pydantic des réponses
  routers/           routes HTTP (une par section du contrat)
  services/          interfaces (interfaces.py), registre, et
    metier/          services métier (P3)
scripts/seed.py      données de démonstration dans Firebase (Auth + Firestore)
tests/               pytest (sans réseau ni Firebase ; test_emulateurs.py avec)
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
