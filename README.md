# SmartAttendance

Application mobile de gestion des absences avec reconnaissance faciale et vocale.

## Structure du projet

- `mobile/` : application Flutter.
- `backend/` : API FastAPI et services IA (voir `backend/README.md`).
- `CONTRAT_API.md` et `CONTRAT_FIRESTORE.md` : contrats communs entre le mobile, l'API et Firestore.

## Guides pour l'équipe

| Je veux… | Guide |
|---|---|
| Tester sans serveur | Mode simulation ci-dessous |
| Configurer Firebase | [docs/SETUP_FIREBASE.md](docs/SETUP_FIREBASE.md) |
| Lancer sur Android | [docs/LANCER_APP_ANDROID.md](docs/LANCER_APP_ANDROID.md) |
| Vérifier le fonctionnement | [docs/TESTS_MANUELS.md](docs/TESTS_MANUELS.md) |
| Travailler sur le backend | [backend/README.md](backend/README.md) |

Pour un nouveau membre en mode réel : consulter `SETUP_FIREBASE.md` (partie B, étapes 3 et 6), puis `LANCER_APP_ANDROID.md`, puis `TESTS_MANUELS.md`.

Fichiers personnels, **jamais dans Git** : `backend/.env`, `*firebase-adminsdk*.json`, `mobile/android/app/google-services.json`, `mobile/dart_defines.json`, `.firebaserc`.

## État d'avancement

| Partie | État |
|---|---|
| Mobile Flutter | Écrans des 3 rôles, mode simulation et repositories API ; 133 tests précédemment recensés |
| Backend FastAPI (P2) | 51 routes du contrat, schémas, contrôle des rôles, session et tests de conformité |
| Services métier (P3) | Référentiel, comptes, séances, appel et validation, absences, accueil étudiant, réclamations, notifications, tableau de bord, paramètres ; Firestore ou mémoire ; 219 tests backend précédemment recensés |
| Firebase (P4) | Projet créé, règles, index, émulateurs, script `backend/scripts/seed.py` ; mode réel précédemment testé sur Android |
| Configuration du serveur | Modification dynamique de l'IP et du port depuis Login, à valider sur Android |
| IA (visage, voix) | Intégration après stabilisation de l'appel manuel |

## 1. Prérequis

- Flutter SDK et Android Studio (SDK Android et Platform Tools).
- Python 3.11 ou plus récent.
- Git.
- Téléphone Android ou émulateur.
- Accès au projet Firebase de l'équipe pour le mode réel.

Exécuter `flutter doctor` pour vérifier l'installation Flutter.

## 2. Mode simulation (sans Firebase ni backend)

Depuis la racine du projet :

```bash
cd mobile
flutter pub get
flutter run --dart-define=USE_MOCK=true
```

Sur Chrome :

```bash
flutter run -d chrome --dart-define=USE_MOCK=true
```

Le mode simulation est activé par défaut (`flutter run` suffit). Il utilise des données fictives ; Firebase, FastAPI et les traitements IA réels ne sont pas nécessaires.

## 3. Configurer Firebase avant le mode réel

Cette configuration est nécessaire avant le premier lancement réel. Utiliser le projet Firebase existant de l'équipe, et suivre [docs/SETUP_FIREBASE.md](docs/SETUP_FIREBASE.md) pour les valeurs exactes.

### 3.1 Firebase côté mobile

1. Obtenir l'accès au projet dans [Firebase Console](https://console.firebase.google.com/).
2. Dans les paramètres du projet, sélectionner l'application Android correspondant à l'identifiant Android du projet Flutter.
3. Récupérer `google-services.json` et le placer dans `mobile/android/app/google-services.json`.
4. Vérifier que Firebase Authentication (Email/Mot de passe) est activé et que les comptes de test existent.
5. Vérifier que Cloud Firestore est configuré et que les règles, index et données initiales prévus par le projet sont disponibles. Ne pas ouvrir les règles en accès public.

### 3.2 Firebase côté backend

Un membre autorisé doit fournir un compte de service Firebase Admin dédié au backend. Conserver sa clé JSON uniquement sur le PC serveur, hors Git et hors application mobile.

Créer `backend/.env` à partir de `.env.example` si ce fichier n'existe pas, puis configurer notamment :

```dotenv
AUTH_MODE=firebase
DATA_BACKEND=firestore
FIREBASE_CREDENTIALS=C:/chemin/vers/firebase-adminsdk.json
```

Le chemin est un exemple à remplacer. Compléter les autres variables selon `.env.example` et le guide Firebase. Le mobile et le backend doivent utiliser le même projet Firebase. Si les comptes ou données initiales manquent, suivre le guide pour utiliser `backend/scripts/seed.py` avec l'autorisation de l'équipe.

## 4. Installer le backend (une seule fois)

### Windows — CMD

Depuis la racine du projet :

```cmd
cd backend
python -m venv .venv
.venv\Scripts\activate.bat
python -m pip install -r requirements-dev.txt
```

Si `.env` n'existe pas :

```cmd
if not exist .env copy .env.example .env
```

### Windows — PowerShell

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements-dev.txt
if (!(Test-Path .env)) { Copy-Item .env.example .env }
```

Si PowerShell bloque l'activation, utiliser CMD ou directement `.venv\Scripts\python.exe` à la place de `python`.

### Linux / Ubuntu

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements-dev.txt
[ -f .env ] || cp .env.example .env
```

Si nécessaire : `sudo apt install python3-venv`.

Si un environnement virtuel existe déjà, le réutiliser plutôt que le recréer. Pour le mode réel, configurer ensuite `.env` comme indiqué à la section 3.

## 5. Lancer l'application en mode réel sur un téléphone Android

### Étape 1 — Lancer FastAPI sur le PC (terminal 1)

Sous Windows CMD :

```cmd
cd C:\Users\pc\Desktop\SmartAttendance\backend
.venv\Scripts\activate.bat
python -m uvicorn app.main:create_app --factory --host 0.0.0.0 --port 8000 --reload
```

Sous PowerShell, remplacer la commande d'activation par `.\.venv\Scripts\Activate.ps1`.

Sous Linux, depuis `backend/`, activer avec `source .venv/bin/activate`, puis utiliser la même commande Uvicorn.

Adapter le chemin du projet à son PC. Garder ce terminal ouvert.

Vérifier :

- http://localhost:8000/health → `{"status":"ok"}`
- http://localhost:8000/docs → documentation interactive.
- La racine `/` n'a pas de route : une réponse introuvable est normale.

### Étape 2 — Récupérer l'adresse IP du PC

Dans un autre terminal Windows :

```cmd
ipconfig
```

Relever l'adresse IPv4 de la carte Wi-Fi ou Ethernet utilisée. Exemple : `192.168.1.105`.

Sur Linux : `ip addr`.

Le téléphone et le PC doivent pouvoir communiquer sur le même réseau local. Autoriser si nécessaire le port TCP 8000 dans le pare-feu Windows, uniquement sur le réseau privé de confiance. Ne pas désactiver le pare-feu.

### Étape 3 — Connecter le téléphone Android

1. Activer les options développeur (appuyer plusieurs fois sur le numéro de build dans les paramètres Android).
2. Activer le débogage USB.
3. Brancher le téléphone au PC avec un câble USB de données.
4. Accepter la demande d'autorisation de débogage sur le téléphone.
5. Vérifier la détection :

```bash
adb devices
flutter devices
```

Le téléphone doit apparaître dans la liste. Le débogage sans fil est également possible ; voir le guide Android.

### Étape 4 — Lancer Flutter (terminal 2)

```cmd
cd C:\Users\pc\Desktop\SmartAttendance\mobile
flutter pub get
flutter run --dart-define=USE_MOCK=false
```

Si plusieurs appareils sont disponibles :

```bash
flutter devices
flutter run -d DEVICE_ID --dart-define=USE_MOCK=false
```

Remplacer `DEVICE_ID` par l'identifiant affiché par Flutter.

**Il n'est plus nécessaire de passer `--dart-define=API_BASE_URL`** avec la version intégrant la configuration dynamique du serveur.

Le mode réel est prévu pour Android. Sur Chrome et Linux, utiliser le mode simulation. Le mode réel utilise Firebase Authentication et les jetons Firebase ; le backend doit donc être configuré avec `AUTH_MODE=firebase`.

### Étape 5 — Configurer l'adresse IP depuis Login

Sur le téléphone :

1. Ouvrir la page Login de SmartAttendance.
2. Appuyer sur l'icône de paramètres ou sur « Configurer le serveur ».
3. Saisir l'adresse IPv4 du PC, par exemple `192.168.1.105`.
4. Saisir le port `8000`.
5. Pour un serveur HTTP local, désactiver HTTPS uniquement en mode debug avec des comptes et données de test fictifs.
6. Appuyer sur « Tester la connexion ».
7. Si le test réussit, appuyer sur « Enregistrer ».
8. Revenir au Login et se connecter avec un compte de test Firebase.

| Paramètre | Exemple local de développement |
|---|---|
| Adresse IP | `192.168.1.105` |
| Port | `8000` |
| HTTPS | Désactivé uniquement pour les tests HTTP en debug |
| URL obtenue | `http://192.168.1.105:8000` |

Le test `/health` vérifie la disponibilité du serveur, pas son identité ni le fonctionnement complet de Firebase.

L'adresse est enregistrée sur le téléphone avec SharedPreferences. Si l'IP du PC change, modifier simplement la configuration depuis Login, sans réinstaller ni recompiler l'application. La première installation doit toutefois inclure cette fonctionnalité.

Pour un émulateur Android standard, l'adresse par défaut est `10.0.2.2` et le port `8000`. Sur un téléphone physique, utiliser l'IP réseau du PC, pas `localhost`.

**Sécurité :** le mode réel avec Firebase peut être testé avec des comptes fictifs. Pour des données personnelles ou biométriques réelles, utiliser HTTPS avec un certificat valide correspondant à l'adresse du serveur. Ne jamais désactiver la validation des certificats. La version release nécessite une configuration HTTPS adaptée.

### Étape 6 — Se connecter avec les comptes de test

Après avoir configuré l’adresse IP et enregistré la configuration, revenir à la page Login et utiliser l’un des comptes de test suivants :

| Rôle | Email |
|---|---|
| Administrateur | `scolarite@fstg.ac.ma` |
| Professeur | `k.benjelloun@fstg.ac.ma` |
| Étudiant | `y.elidrissi@fstg.ac.ma` |

**Mot de passe commun :** `DemoSmart2026`

Ces comptes doivent être configurés dans Firebase Authentication et associés aux profils et rôles correspondants dans Firestore. Ils sont exclusivement destinés aux tests avec des données fictives. Ne pas réutiliser ce mot de passe en production ni publier des identifiants donnant accès à des données réelles.

## 6. Tester le backend seul (sans Firebase)

Dans `backend/.env` :

```dotenv
AUTH_MODE=dev
DATA_BACKEND=memoire
```

Démarrer le serveur depuis l'environnement virtuel :

```bash
python -m uvicorn app.main:create_app --factory --reload --port 8000
```

Le jeton local est `dev:<uid>`. Comptes de démonstration : `a1` (admin), `p1` (professeur), `e1` (étudiante), `x1` (désactivé).

```bash
curl -X POST http://localhost:8000/api/session -H "Authorization: Bearer dev:e1"
```

Sous Windows PowerShell, utiliser `curl.exe` à la place de `curl` si nécessaire. Ce mode backend ne remplace pas le mode Firebase attendu par le mobile réel.

## 7. Lancer les tests

Backend (depuis `backend/`, environnement virtuel activé) :

```bash
python -m pytest
```

Mobile (depuis `mobile/`) :

```bash
flutter analyze
flutter test
```

## 8. Résolution des problèmes

| Erreur | Solution |
|---|---|
| `No module named uvicorn` | Activer le bon environnement virtuel puis `python -m pip install -r requirements-dev.txt`. Vérifier avec `python -m uvicorn --version`. |
| Téléphone non détecté | Vérifier le câble, le débogage USB, l'autorisation ADB et `flutter devices`. |
| Serveur inaccessible | Vérifier IP, port, réseau, pare-feu et `--host 0.0.0.0`. Tester `/health` depuis le navigateur du téléphone. |
| `Address already in use` | Arrêter le serveur existant avec Ctrl+C ou choisir un autre port et le modifier dans Login. |
| Firebase non configuré | Vérifier `.env`, `FIREBASE_CREDENTIALS`, `google-services.json` et les droits du projet. |
| Erreur HTTP cleartext | Utiliser le mode debug pour les tests fictifs locaux ou configurer HTTPS correctement. |
| Authentification refusée | Vérifier que le compte Firebase et son profil Firestore existent, et que le backend utilise le même projet Firebase. |

Pour identifier un processus utilisant le port 8000 : sous Windows `netstat -ano | findstr :8000` ; sous Linux `lsof -i :8000`. Identifier le processus avant de l'arrêter.

## 9. Modifier le mode par défaut

Fichier : `mobile/lib/core/config/app_config.dart`.

- `true` : mode simulation.
- `false` : mode réel.

Préférer le paramètre `--dart-define=USE_MOCK=true` ou `false` pour éviter de modifier le code partagé.

## Recommandation pour l'équipe

Pour travailler sur les écrans indépendamment du backend :

```bash
cd mobile
flutter pub get
flutter run -d chrome --dart-define=USE_MOCK=true
```

Le backend peut être testé séparément en mode local avec pytest, curl et `/docs`.

## Organisation des branches

- Les branches de fonctionnalité sont fusionnées dans `feature/frontend-mobile` par pull request.
- `feature/ia-integration` est la branche utilisée pour l'intégration IA et la configuration dynamique du serveur.
- `main` n'est mis à jour qu'à la fin, une fois l'ensemble validé.
- Toute modification de `CONTRAT_API.md` ou `CONTRAT_FIRESTORE.md` doit être validée par l'équipe.
