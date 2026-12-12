# SmartAttendance

Application mobile de gestion des absences avec reconnaissance faciale et vocale.

## Structure du projet

- `mobile/` : application Flutter.
- `backend/` : API FastAPI et services IA.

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

Sur Google Chrome :

```bash
flutter run -d chrome --dart-define=USE_MOCK=false
```

Dans ce mode, l'application communique avec Firebase Authentication et le backend FastAPI pour utiliser les données réelles.

### 4. Modifier le mode par défaut

Le mode de fonctionnement peut également être modifié dans le fichier :

```text
mobile/lib/core/config/app_config.dart
```

- `true` : mode simulation.
- `false` : mode réel.

## Recommandation pour l'équipe

Tant que Firebase et le backend ne sont pas opérationnels, utilisez le mode simulation :

```bash
cd mobile
flutter pub get
flutter run -d chrome --dart-define=USE_MOCK=true
```

Cela permet à chaque membre de l'équipe de tester le frontend indépendamment de l'avancement du backend.