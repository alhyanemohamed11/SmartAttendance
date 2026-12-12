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

Une seule personne crée le projet, puis ajoute les autres membres
(Paramètres du projet → Utilisateurs et autorisations).

### 1. Créer le projet

1. https://console.firebase.google.com → **Ajouter un projet** (Google
   Analytics n'est pas nécessaire). Noter l'**identifiant du projet**
   (ex. `smartattendance-fstg`).
2. **Authentication** → Commencer → **Adresse e-mail/Mot de passe** → Activer.
3. **Firestore Database** → Créer une base → **mode production** →
   emplacement `eur3 (europe-west)` ou proche. L'emplacement ne peut plus être
   changé ensuite.

### 2. Clé du compte de service (backend)

1. Paramètres du projet → **Comptes de service** → **Générer une nouvelle clé
   privée**.
2. Ranger le fichier **hors du dépôt**, par exemple
   `~/secrets/smartattendance-firebase-adminsdk.json`. Il donne un accès
   administrateur complet : ne jamais l'envoyer par chat, mail ou Git.
3. Dans `backend/.env` :

   ```
   AUTH_MODE=firebase
   DATA_BACKEND=firestore
   FIREBASE_CREDENTIALS=/home/<vous>/secrets/smartattendance-firebase-adminsdk.json
   ```

   (lignes `*_EMULATOR_HOST` commentées).

### 3. Déployer les règles et les index

Depuis la racine du dépôt :

```bash
cp .firebaserc.example .firebaserc
```

Remplacer `VOTRE-PROJET-FIREBASE` par l'identifiant du projet dans
`.firebaserc`, puis :

```bash
firebase login
```

```bash
firebase deploy --only firestore:rules,firestore:indexes
```

La construction des index prend quelques minutes (console → Firestore →
Index).

### 4. Données de démonstration

Dans `backend/` :

```bash
python -m scripts.seed --mot-de-passe 'UnMotDePasseDeDemo'
```

- Crée 36 comptes Firebase Auth (UID `a1`, `p1`, `e1`… comme le mode local)
  avec le *custom claim* `role`, tous avec ce mot de passe.
- Écrit le référentiel, les séances autour de la date du jour, les absences,
  réclamations, notifications et le journal.
- Refuse d'écrire dans une base déjà remplie. `--reinitialiser` efface les
  collections SmartAttendance et recrée la démonstration (confirmation
  demandée ; les comptes créés depuis l'application, eux, restent dans
  Firebase Auth). Refusé si `APP_ENV=production`.
- Aucune donnée biométrique : les étudiants marqués « enrôlés » n'ont pas
  d'embedding et devront être ré-enrôlés quand les modules IA seront prêts.

Comptes : `scolarite@fstg.ac.ma` (admin), `k.benjelloun@fstg.ac.ma`
(professeur), `y.elidrissi@fstg.ac.ma` (étudiante)…

> Créer les utilisateurs **par l'API** (écran admin ou `POST /api/utilisateurs`),
> pas dans la console : un compte créé dans la console n'a pas de document
> `utilisateurs/{uid}` et reçoit 403 `profil_introuvable`.

### 5. Application Android

1. Paramètres du projet → **Ajouter une application** → Android, nom du
   package : `com.smartattendance.smart_attendance`.
2. Télécharger `google-services.json` et le placer dans
   `mobile/android/app/` (modèle : `google-services.json.example`). Le plugin
   Gradle n'est appliqué que si ce fichier existe.
3. Lancer le backend (`--host 0.0.0.0` pour qu'un émulateur Android ou un
   téléphone le joigne), puis le mobile en mode réel sur un émulateur
   Android ou un téléphone :

   ```bash
   cd mobile
   flutter run --dart-define-from-file=dart_defines.json
   ```

   avec `dart_defines.json` copié depuis `dart_defines.example.json`
   (`API_BASE_URL` : `http://10.0.2.2:8000` pour l'émulateur Android,
   l'adresse IP du PC pour un téléphone sur le même Wi-Fi).

> Le mode réel du mobile ne fonctionne aujourd'hui que sur **Android** : la
> configuration Firebase vient de `google-services.json`. Le web (Chrome) et
> Linux demanderaient un `firebase_options.dart` (FlutterFire CLI) ; Firebase
> n'existe pas pour Linux desktop. Utiliser `USE_MOCK=true` sur ces cibles.

## Dépannage

| Symptôme | Cause probable |
|---|---|
| `Firebase n'est pas configuré` au démarrage du backend | `FIREBASE_CREDENTIALS` vide ou faux chemin, et pas d'émulateur dans `.env` |
| 401 `token_invalide` alors que la connexion mobile réussit | le mobile (`google-services.json`) et le backend (clé du compte de service) ne sont pas sur le même projet |
| 403 `profil_introuvable` | compte Auth sans document `utilisateurs/{uid}` (créé dans la console) |
| 403 `compte_desactive` | compte désactivé par un admin (aussi désactivé dans Firebase Auth) |
| `La base contient déjà des données` (seed) | relancer avec `--reinitialiser` (efface la démonstration) |
| `Address already in use` (émulateurs) | un émulateur tourne déjà : `lsof -i :8085` puis `kill <PID>` |
| `firebase-tools will drop support for Java < 25` | simple avertissement, les émulateurs fonctionnent avec Java 21 |
