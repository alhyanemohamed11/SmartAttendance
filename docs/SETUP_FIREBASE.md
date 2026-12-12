# Mise en place de Firebase – SmartAttendance

Deux façons de faire tourner le backend avec Firebase :

| | A. Émulateurs (local) | B. Projet Firebase réel |
|---|---|---|
| Compte Google, projet | non | oui |
| Pour quoi | développer et tester le backend en mode Firebase | faire tourner le **mobile** en mode réel, la démo |
| Données | effacées à l'arrêt des émulateurs | persistantes |

Le modèle de données est décrit dans `CONTRAT_FIRESTORE.md`. Le mobile n'accède
**jamais** directement à Firestore : seules l'authentification (Firebase Auth)
et l'API FastAPI sont utilisées.

Fichiers fournis à la racine du dépôt :

| Fichier | Rôle |
|---|---|
| `firestore.rules` | refuse tout accès client (le backend passe par l'Admin SDK) |
| `firestore.indexes.json` | index composites de `CONTRAT_FIRESTORE.md` §4 ; embeddings non indexés |
| `firebase.json` | règles, index et ports des émulateurs (Auth 9099, Firestore 8085) |
| `.firebaserc.example` | à copier en `.firebaserc` avec l'identifiant du projet |
| `backend/scripts/seed.py` | comptes et données de démonstration |

> **Ne jamais versionner** : `backend/.env`, la clé du compte de service
> (`*firebase-adminsdk*.json`), `mobile/android/app/google-services.json`,
> `.firebaserc`. Le `.gitignore` racine les ignore déjà.

## Prérequis communs

- Le backend installé (`backend/README.md`) et son environnement virtuel activé.
- Firebase CLI (Node.js 18 ou plus) :

  ```bash
  npm install -g firebase-tools
  ```

  Sans droits d'installation globale : remplacer `firebase` par
  `npx firebase-tools` dans les commandes ci-dessous.

## A. Émulateurs (sans projet Firebase)

Il faut aussi Java 21 ou plus (`java -version` ; sous Ubuntu :
`sudo apt install openjdk-21-jre-headless`).

1. Démarrer les émulateurs depuis la **racine** du dépôt (terminal 1) :

   ```bash
   firebase emulators:start --only firestore,auth --project demo-smartattendance
   ```

   Le préfixe `demo-` indique un projet fictif : rien n'est envoyé à Google.

2. Dans `backend/.env` :

   ```
   AUTH_MODE=firebase
   DATA_BACKEND=firestore
   FIREBASE_CREDENTIALS=
   FIRESTORE_EMULATOR_HOST=127.0.0.1:8085
   FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099
   ```

3. Créer les données de démonstration (terminal 2, dans `backend/`) :

   ```bash
   python -m scripts.seed --mot-de-passe 'DemoSmart2026'
   ```

4. Lancer le backend :

   ```bash
   uvicorn app.main:create_app --factory --reload --port 8000
   ```

5. Obtenir un vrai jeton Firebase (émis par l'émulateur) et appeler l'API :

   ```bash
   TOKEN=$(curl -s "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo" \
     -H "Content-Type: application/json" \
     -d '{"email":"y.elidrissi@fstg.ac.ma","password":"DemoSmart2026","returnSecureToken":true}' \
     | python3 -c "import sys, json; print(json.load(sys.stdin)['idToken'])")
   ```

   ```bash
   curl -s localhost:8000/api/me/accueil -H "Authorization: Bearer $TOKEN"
   ```

6. Tests sur les émulateurs (règles de sécurité, seed, API en mode Firebase) :

   ```bash
   FIRESTORE_EMULATOR_HOST=127.0.0.1:8085 FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 pytest tests/test_emulateurs.py
   ```

   Sans émulateurs, ces tests sont simplement ignorés (`skipped`).

Pour revenir au mode local sans Firebase : `AUTH_MODE=dev`,
`DATA_BACKEND=memoire`, et commenter les deux lignes `*_EMULATOR_HOST`.

## B. Projet Firebase réel

Une seule personne crée le projet (le **responsable**), puis donne accès aux
autres. Les libellés ci-dessous sont ceux de la console en anglais.

### 1. Créer le projet (responsable, une fois)

1. https://console.firebase.google.com → **Create a project** → nom, par
   exemple `smartattendance-fstg` (Google Analytics : inutile).
2. **Build → Authentication → Get started → Sign-in method →
   Email/Password → Enable → Save**.
3. **Build → Firestore Database → Create database** → emplacement
   **eur3 (europe-west)** (définitif) → **Start in production mode** →
   **Create**.
4. Noter l'**ID du projet** : ⚙ à côté de *Project Overview* → **Project
   settings → General → Project ID** (en minuscules, avec des tirets ; ce
   n'est pas le *Project name*).

### 2. Donner accès à l'équipe (responsable)

⚙ → **Project settings → Users and permissions → Add member** : email Google
de chaque membre, rôle **Editor**. Chacun peut alors télécharger lui-même les
fichiers des étapes 3 et 6 : **aucun fichier secret ne circule** par chat,
mail ou Git.

### 3. Clé du compte de service (chaque membre qui lance le backend)

1. ⚙ → **Project settings → Service accounts → Generate new private key →
   Generate key**.
2. Ranger le fichier **hors du dépôt** :

   ```bash
   mkdir -p ~/secrets && mv ~/Downloads/*firebase-adminsdk*.json ~/secrets/smartattendance-firebase-adminsdk.json
   ```

   (Ubuntu en français : `~/Téléchargements`). Cette clé donne un accès
   administrateur complet : ne jamais l'envoyer ni la versionner. En cas de
   fuite, la supprimer dans la console (*Service accounts → Manage service
   account permissions*).
3. Dans `backend/.env` (attention à l'orthographe : `firestore`) :

   ```bash
   cd backend
   sed -i -e 's/^AUTH_MODE=.*/AUTH_MODE=firebase/' -e 's/^DATA_BACKEND=.*/DATA_BACKEND=firestore/' -e "s|^FIREBASE_CREDENTIALS=.*|FIREBASE_CREDENTIALS=$HOME/secrets/smartattendance-firebase-adminsdk.json|" .env
   ```

   Vérifier :

   ```bash
   grep -E "AUTH_MODE|DATA_BACKEND|FIREBASE_CREDENTIALS|EMULATOR" .env
   ```

   Attendu : `AUTH_MODE=firebase`, `DATA_BACKEND=firestore`, le chemin de la
   clé, et aucune ligne `*_EMULATOR_HOST` active (sans `#` devant).

### 4. Déployer les règles et les index (responsable, après chaque modification)

Depuis la racine du dépôt :

```bash
sudo npm install -g firebase-tools
```

```bash
cp .firebaserc.example .firebaserc && sed -i 's/VOTRE-PROJET-FIREBASE/<ID du projet>/' .firebaserc
```

```bash
firebase login
```

```bash
firebase deploy --only firestore:rules,firestore:indexes
```

Attendu : `✔ Deploy complete!`. La construction des index prend quelques
minutes (console → Firestore → *Indexes*).

### 5. Données de démonstration (responsable, une fois)

Dans `backend/`, environnement virtuel activé (`source .venv/bin/activate`) :

```bash
python -m scripts.seed --mot-de-passe 'UnMotDePasseDeDemo'
```

Attendu : `comptes_crees=36`, `documents_ecrits=360`.

- Crée 36 comptes Firebase Auth (UID `a1`, `p1`, `e1`… comme le mode local)
  avec le *custom claim* `role`, tous avec ce mot de passe (à communiquer à
  l'équipe de vive voix, pas sur Git).
- Écrit le référentiel, les séances autour de la date du jour, les absences,
  réclamations, notifications et le journal.
- Refuse d'écrire dans une base déjà remplie. `--reinitialiser` efface les
  collections SmartAttendance et recrée la démonstration (confirmation
  demandée ; les comptes créés depuis l'application restent dans Firebase
  Auth). Refusé si `APP_ENV=production`.
- Aucune donnée biométrique : les étudiants marqués « enrôlés » n'ont pas
  d'embedding et devront être ré-enrôlés quand les modules IA seront prêts.

> Créer les utilisateurs **par l'application** (écran admin) ou
> `POST /api/utilisateurs`, pas dans la console : un compte créé dans la
> console n'a pas de document `utilisateurs/{uid}` et reçoit 403
> `profil_introuvable`.

### 6. Application Android (chaque membre qui lance le mobile)

1. Une seule fois pour le projet (responsable) : ⚙ → **Project settings →
   General → Your apps → icône Android** → **Android package name** :
   `com.smartattendance.smart_attendance` (exactement) → *App nickname*
   facultatif, *SHA-1* inutile → **Register app**. Ignorer les étapes
   *Add Firebase SDK* (déjà fait dans le projet) → **Continue to console**.
2. Chaque membre : ⚙ → **Project settings → General → Your apps** → l'app
   Android → **google-services.json** (téléchargement), puis :

   ```bash
   mv ~/Downloads/google-services.json mobile/android/app/
   ```

3. Lancer l'app : **`docs/LANCER_APP_ANDROID.md`**, puis vérifier avec
   **`docs/TESTS_MANUELS.md`**.

> Le mode réel du mobile ne fonctionne que sur **Android** : la configuration
> Firebase vient de `google-services.json`. Le web (Chrome) et Linux
> demanderaient un `firebase_options.dart` (FlutterFire CLI) ; Firebase
> n'existe pas pour Linux desktop. Utiliser `USE_MOCK=true` sur ces cibles.

## Dépannage

| Symptôme | Cause probable |
|---|---|
| `Firebase n'est pas configuré` au démarrage du backend | `FIREBASE_CREDENTIALS` vide ou faux chemin, et pas d'émulateur dans `.env` |
| `Input should be 'firestore' or 'memoire'` | faute de frappe dans `.env` (ex. `firstore`) |
| `error: externally-managed-environment` (pip) | environnement virtuel non activé : `source .venv/bin/activate` dans `backend/` |
| `cp: cannot stat '.firebaserc.example'` | la branche ne contient pas encore les fichiers Firebase : `git pull` sur la branche à jour |
| 401 `token_invalide` alors que la connexion mobile réussit | le mobile (`google-services.json`) et le backend (clé du compte de service) ne sont pas sur le même projet |
| 403 `profil_introuvable` | compte Auth sans document `utilisateurs/{uid}` (créé dans la console) |
| 403 `compte_desactive` | compte désactivé par un admin (aussi désactivé dans Firebase Auth) |
| `La base contient déjà des données` (seed) | relancer avec `--reinitialiser` (efface la démonstration) |
| `Address already in use` (émulateurs) | un émulateur tourne déjà : `lsof -i :8085` puis `kill <PID>` |
| `firebase-tools will drop support for Java < 25` | simple avertissement, les émulateurs fonctionnent avec Java 21 |
