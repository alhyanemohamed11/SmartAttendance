# SmartAttendance

Application mobile de gestion des absences avec reconnaissance faciale et vocale.

## Structure du projet

- `mobile/` : application Flutter.
- `backend/` : API FastAPI et services IA (voir `backend/README.md`).
- `CONTRAT_API.md` et `CONTRAT_FIRESTORE.md` : contrats communs entre le mobile, l'API et Firestore.

## Guides pour l'équipe

| Je veux… | Guide |
|---|---|
| Tester l'app sans rien installer côté serveur | « Mode simulation » ci-dessous |
| Configurer Firebase (projet, clé du backend, règles, données de démo) | [`docs/SETUP_FIREBASE.md`](docs/SETUP_FIREBASE.md) |
| Lancer l'app en mode réel sur Android (Android Studio, téléphone par câble ou Wi-Fi) | [`docs/LANCER_APP_ANDROID.md`](docs/LANCER_APP_ANDROID.md) |
| Vérifier que tout fonctionne (plan de test pas à pas) | [`docs/TESTS_MANUELS.md`](docs/TESTS_MANUELS.md) |
| Travailler sur le backend | [`backend/README.md`](backend/README.md) |

Ordre pour un nouveau membre en mode réel : `SETUP_FIREBASE.md` (partie B,
étapes 3 et 6), puis `LANCER_APP_ANDROID.md`, puis `TESTS_MANUELS.md`.
Fichiers personnels, **jamais dans Git** : `backend/.env`, la clé
`*firebase-adminsdk*.json`, `mobile/android/app/google-services.json`,
`mobile/dart_defines.json`, `.firebaserc`.

## État d'avancement

| Partie | État |
|---|---|
| Mobile Flutter | Écrans des 3 rôles, mode simulation et repositories API ; 133 tests |
| Backend FastAPI (P2) | Les 51 routes du contrat exposées avec schémas et contrôle des rôles ; session fonctionnelle ; tests de conformité au contrat |
| Services métier (P3) | Référentiel, comptes, séances, appel et validation, absences, accueil étudiant, réclamations, notifications, tableau de bord, paramètres ; Firestore ou démo en mémoire ; 219 tests backend |
| Firebase (P4) | Projet Firebase créé ; règles, index, émulateurs, script de données initiales (`backend/scripts/seed.py`) ; mode réel testé sur un téléphone Android |
| IA (visage, voix) | Après stabilisation de l'appel manuel |

## Lancer l'application Flutter

### 1. Installer les dépendances

```bash
cd mobile
flutter pub get
```

### 2. Mode simulation (sans Firebase et sans backend)

Actuellement, il est possible de tester l'application sans configurer Firebase ni démarrer le serveur FastAPI.

Pour lancer l'application sur Google Chrome :

```bash
flutter run -d chrome --dart-define=USE_MOCK=true
```

Pour lancer l'application sur un téléphone ou un émulateur :

```bash
flutter run --dart-define=USE_MOCK=true
```

Dans ce mode :

- L'application utilise des données fictives (Mock Data).
- Firebase n'est pas nécessaire.
- Le serveur FastAPI n'est pas nécessaire.
- Les interfaces peuvent être testées indépendamment du backend.
- La caméra et les traitements IA restent simulés.

Le mode simulation est activé par défaut. Il est donc également possible d'utiliser simplement :

```bash
flutter run
```

### 3. Mode réel (avec Firebase et FastAPI)

Une fois Firebase configuré et le backend FastAPI opérationnel, lancer l'application avec :

```bash
flutter run --dart-define=USE_MOCK=false
```

Le mode réel fonctionne sur **Android** (émulateur ou téléphone) : la configuration Firebase vient de `mobile/android/app/google-services.json`. Sur Chrome et Linux, utilisez le mode simulation. Étapes complètes : `docs/SETUP_FIREBASE.md` puis `docs/LANCER_APP_ANDROID.md`.

Dans ce mode, l'application communique avec Firebase Authentication et le backend FastAPI pour utiliser les données réelles.

Le mobile envoie alors de vrais jetons Firebase : le backend doit être lancé en mode Firebase (`AUTH_MODE=firebase`, voir ci-dessous). Par défaut, l'application appelle `http://10.0.2.2:8000` (la machine hôte vue depuis l'émulateur Android) ; pour une autre adresse :

```bash
flutter run --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=http://192.168.1.20:8000
```

## Lancer le backend FastAPI

Python 3.11 ou plus récent. Détails, mode Firebase et structure du code : `backend/README.md`.

### 1. Installer (une seule fois)

Sur Ubuntu, si la création de l'environnement virtuel échoue : `sudo apt install python3-venv`.

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements-dev.txt
cp .env.example .env
```

### 2. Lancer les tests

```bash
pytest
```

### 3. Démarrer le serveur (mode local, sans Firebase)

Le fichier `.env` d'exemple utilise `AUTH_MODE=dev` et `DATA_BACKEND=memoire` : aucun projet Firebase n'est nécessaire.

```bash
uvicorn app.main:create_app --factory --reload --port 8000
```

- `http://localhost:8000/health` → `{"status": "ok"}`
- `http://localhost:8000/docs` → documentation interactive
- La racine `/` n'a pas de route : elle répond `{"code": "introuvable", ...}`, c'est normal.

En mode local, le jeton est `dev:<uid>`. Comptes de démonstration : `a1` (admin), `p1` (professeur), `e1` (étudiante), `x1` (compte désactivé).

```bash
curl -X POST http://localhost:8000/api/session -H "Authorization: Bearer dev:e1"
```

Pour qu'un émulateur ou un téléphone joigne le serveur, ajouter `--host 0.0.0.0`.

### En cas de problème

- `Address already in use` : un serveur tourne déjà sur le port 8000. L'arrêter avec Ctrl + C dans son terminal, ou trouver son PID avec `lsof -i :8000` puis `kill <PID>` (`kill -9 <PID>` s'il ne s'arrête pas). Ou utiliser un autre port : `--port 8001`.
- `Firebase n'est pas configuré` au démarrage : `.env` demande le mode Firebase sans compte de service ; revenir à `AUTH_MODE=dev` et `DATA_BACKEND=memoire`, ou renseigner `FIREBASE_CREDENTIALS`.

### 4. Modifier le mode par défaut

Le mode de fonctionnement peut également être modifié dans le fichier :

```text
mobile/lib/core/config/app_config.dart
```

- `true` : mode simulation.
- `false` : mode réel.

## Recommandation pour l'équipe

Pour travailler sur les écrans sans dépendre du serveur ni de Firebase, utilisez le mode simulation :

```bash
cd mobile
flutter pub get
flutter run -d chrome --dart-define=USE_MOCK=true
```

Cela permet à chaque membre de l'équipe de tester le frontend indépendamment de l'avancement du backend. Le backend se teste de son côté en mode local (`AUTH_MODE=dev`), avec `pytest`, `curl` ou `/docs`.

## Organisation des branches

- Le travail se fait sur les branches de fonctionnalité, fusionnées dans `feature/frontend-mobile` par pull request.
- `main` n'est mis à jour qu'à la fin, une fois l'ensemble validé.
- Toute modification de `CONTRAT_API.md` ou `CONTRAT_FIRESTORE.md` est validée par toute l'équipe avant d'être appliquée.