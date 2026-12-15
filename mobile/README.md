
# SmartAttendance — Application mobile

Application Flutter de gestion des présences.

## 1. Prérequis

- Flutter SDK.
- Android Studio.
- SDK Android.
- Téléphone Android ou émulateur.
- Firebase configuré pour le mode réel.
- Backend FastAPI accessible.

Vérifier l'installation :

```bash
flutter doctor
```

## 2. Installation

Depuis la racine du projet :

```bash
cd mobile
flutter pub get
```

Le fichier Firebase Android doit être disponible dans :

android/app/google-services.json

Ce fichier ne doit pas être publié dans Git.

## 3. Lancement

### Mode réel (par défaut)

```bash
flutter run
```

Pour sélectionner un appareil :

```bash
flutter devices
flutter run -d DEVICE_ID
```

Le mode réel utilise Firebase Authentication,
FastAPI et Firestore.

### Mode simulation

```bash
flutter run --dart-define=USE_MOCK=true
```

Sur Chrome :

```bash
flutter run -d chrome --dart-define=USE_MOCK=true
```

Le mode simulation ne nécessite ni Firebase ni FastAPI.

## 4. Configuration du serveur

Depuis l'écran Login :

1. Ouvrir la configuration du serveur.
2. Saisir l'adresse IP du PC serveur.
3. Saisir le port.
4. Configurer HTTPS.
5. Tester la connexion.
6. Enregistrer.

Exemples :

- Émulateur Android : http://10.0.2.2:8000
- Téléphone physique : http://192.168.1.105:8000

L'adresse IP du PC est un exemple à adapter.

Utiliser HTTPS pour les données personnelles réelles.

## 5. Parcours professeur

### Appel manuel

1. Se connecter.
2. Sélectionner une séance.
3. Choisir le mode Manuel.
4. Modifier les statuts des étudiants.
5. Valider l'appel.

### Appel facial

1. Sélectionner une séance.
2. Choisir le mode Visage.
3. Autoriser la caméra.
4. Enregistrer une courte vidéo de la salle.
5. Arrêter l'enregistrement.
6. Prévisualiser la vidéo.
7. Envoyer la vidéo à FastAPI.
8. Attendre les propositions.
9. Vérifier et corriger les résultats.
10. Valider l'appel.

Contraintes vidéo :

- MP4.
- 15 secondes maximum.
- 30 Mo maximum.
- Résolution cible : 720p.
- Sans audio en mode facial.

L'extraction des frames est réalisée côté serveur.

Si le moteur IA est indisponible, utiliser l'appel manuel.

### Appel vocal et combiné

Ces modes seront intégrés après la stabilisation
de la reconnaissance faciale.

## 6. Parcours administrateur

- Tableau de bord.
- Gestion des utilisateurs.
- Gestion des étudiants.
- Gestion des groupes et filières.
- Gestion des modules.
- Gestion des affectations.
- Gestion des séances.
- Traitement des réclamations.
- Paramètres IA.

### Enrôlement facial

1. Sélectionner un étudiant.
2. Vérifier son consentement.
3. Capturer une à cinq photos individuelles.
4. Envoyer les photos à FastAPI.
5. Consulter le résultat de l'enrôlement.

Chaque photo doit contenir exactement un visage.

## 7. Parcours étudiant

- Consulter l'assiduité.
- Consulter les absences.
- Consulter les statistiques par module.
- Consulter les notifications.
- Déposer une réclamation.
- Consulter le résultat d'une réclamation.

## 8. Structure

```text
lib/
  main.dart
  app.dart
  core/
    config/
    camera/
    models/
    network/
    mock/
    theme/
  features/
    auth/
    prof/
      data/
      application/
      presentation/
    admin/
      data/
      application/
      presentation/
    etudiant/
      data/
      application/
      presentation/
```

## 9. Repositories API

| Configuration | Repository | Source |
|---|---|---|
| USE_MOCK=false (défaut) | Api...Repository | FastAPI |
| USE_MOCK=true | Fake...Repository | Données fictives |

La configuration est définie dans :

lib/core/config/app_config.dart

Les repositories utilisent les modèles définis
par CONTRAT_API.md.

## 10. Communication IA

| Endpoint | Média |
|---|---|
| /api/enrolement/visage | Photos |
| /api/enrolement/voix | Audios |
| /api/reconnaissance | Vidéo |
| /api/reconnaissance/voix | Audios |
| /api/reconnaissance/combinee | Vidéo et audios |

Les fichiers sont transmis avec Dio en multipart/form-data.

Les requêtes protégées contiennent le jeton Firebase.

## 11. Validation des présences

Les propositions IA peuvent être :

- present
- a_verifier
- non_reconnu

Le professeur doit corriger les statuts incertains.

La validation définitive accepte uniquement :

- present
- absent

L'IA ne valide jamais automatiquement une absence.

## 12. Tests

```bash
flutter analyze
flutter test
```

En cas de problème de compilation :

```bash
flutter clean
flutter pub get
flutter run
```

## 13. Sécurité

- Ne pas publier les fichiers de configuration personnels.
- Ne pas intégrer de clé Firebase Admin dans Flutter.
- Ne pas conserver durablement les médias biométriques.
- Supprimer les fichiers temporaires inutiles.
- Ne pas désactiver la validation des certificats HTTPS.
- Respecter le consentement biométrique.

## 14. Documentation

- ../README.md
- ../CONTRAT_API.md
- ../CONTRAT_FIRESTORE.md
- ../CONTRAT_IA.md
- ../docs/SETUP_FIREBASE.md
- ../docs/LANCER_APP_ANDROID.md
- ../docs/TESTS_MANUELS.md
