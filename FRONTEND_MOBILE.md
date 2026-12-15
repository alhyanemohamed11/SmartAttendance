
# SmartAttendance — Frontend Mobile

> Branche initiale : feature/frontend-mobile
> Branche d'intégration IA : feature/ia-integration
> Périmètre : dossier mobile/

## 1. Objectif

Développer une application Flutter connectée aux services
réels du projet SmartAttendance.

Conserver le design, la navigation et les fonctionnalités
existantes tout en préparant l'intégration IA.

## 2. Règles importantes

- Travailler dans le dossier mobile/.
- Respecter CONTRAT_API.md et CONTRAT_FIRESTORE.md.
- Respecter CONTRAT_IA.md pour les échanges IA.
- Ne pas implémenter les algorithmes IA dans Flutter.
- Ne pas supprimer les fonctionnalités existantes.
- Préserver le design actuel.
- Conserver le mode simulation pour les tests.
- Utiliser le mode réel par défaut.

## 3. Structure technique

| Technologie | Utilisation |
|---|---|
| Flutter / Dart | Application mobile |
| Material 3 | Interfaces |
| go_router | Navigation |
| Riverpod | Gestion d'état |
| Dio | Communication HTTP et multipart |
| Firebase Authentication | Authentification |
| flutter_secure_storage | Stockage sécurisé |
| SharedPreferences | Configuration du serveur |
| camera | Capture des photos et vidéos |
| record | Enregistrements vocaux |

## 4. Étapes de développement

| Étape | Description |
|---|---|
| F1 | Socle technique, thème et navigation |
| F2 | Modèles et sérialisation JSON |
| F3 | Authentification et session réelle |
| F4 | Interfaces de gestion |
| F5 | Repositories API et providers |
| F6 | Espace professeur |
| F7 | Espace étudiant |
| F8 | Espace administrateur |
| F9 | Préparation de l'intégration IA |
| F10 | Tests et documentation |

## 5. Interfaces de gestion

### 5.1 Séances

- Sélection du module.
- Sélection du groupe.
- Sélection de la date.
- Heure de début et de fin.
- Salle.
- Validation des champs.
- Gestion des erreurs.

### 5.2 Modules

- Ajouter un module.
- Consulter les modules.
- Modifier ou supprimer selon les autorisations.

### 5.3 Groupes et filières

- Ajouter un groupe.
- Ajouter une filière.
- Respecter les relations Firestore.

### 5.4 Affectations

Associer :

- Un professeur.
- Un module.
- Un groupe.

### 5.5 Gestion administrative des séances

Permettre la consultation, la création et la modification
des séances selon les opérations autorisées.

### 5.6 Gestion des étudiants

Le formulaire user_form_screen doit notamment permettre
de renseigner le matricule et le groupe.

## 6. Authentification et réseau

- Authentification avec Firebase Authentication.
- Récupération du jeton Firebase.
- Transmission du jeton Bearer à FastAPI.
- Vérification du profil utilisateur.
- Navigation selon le rôle.
- Gestion de la restauration de session.
- Gestion des erreurs réseau.
- Gestion des délais de connexion et de traitement.

Les autorisations sont systématiquement vérifiées
par le backend.

## 7. Mode réel et mode simulation

La configuration se trouve dans :

lib/core/config/app_config.dart

Le mode réel est activé par défaut :

```dart
static const bool useMock = bool.fromEnvironment(
  'USE_MOCK',
  defaultValue: false,
);
```

Lancement réel :

```bash
flutter run
```

Lancement en simulation :

```bash
flutter run --dart-define=USE_MOCK=true
```

Les repositories fictifs sont conservés.

| Mode | Repository |
|---|---|
| Réel | Api...Repository |
| Simulation | Fake...Repository |

L'adresse du serveur est configurable depuis Login.

## 8. Préparation IA côté mobile

### 8.1 Enrôlement facial

L'administrateur doit pouvoir :

- Sélectionner un étudiant.
- Vérifier son consentement biométrique.
- Capturer une à cinq photos individuelles.
- Prévisualiser les photos.
- Supprimer ou reprendre une photo.
- Envoyer les photos à FastAPI.
- Consulter le résultat de l'enrôlement.

Endpoint :

POST /api/enrolement/visage

Champs multipart :

- etudiant_id
- consentement
- photos

### 8.2 Reconnaissance faciale par vidéo

Le professeur doit pouvoir :

- Sélectionner une séance.
- Choisir le mode Visage.
- Autoriser l'accès à la caméra.
- Démarrer un enregistrement vidéo.
- Visualiser la durée.
- Arrêter l'enregistrement.
- Prévisualiser la vidéo.
- Recommencer l'enregistrement.
- Envoyer la vidéo à FastAPI.
- Attendre le résultat de l'analyse.
- Vérifier les propositions de présence.

Contraintes techniques :

- Format MP4.
- Une vidéo par requête.
- Durée maximale : 15 secondes.
- Taille maximale : 30 Mo.
- Résolution cible : 720p.
- Audio désactivé en mode facial.

Endpoint :

POST /api/reconnaissance

Champs multipart :

- seance_id
- video

### 8.3 Reconnaissance vocale

Préparer la capture et la transmission des audios.

Endpoint :

POST /api/reconnaissance/voix

Champs multipart :

- seance_id
- audios

### 8.4 Mode combiné

Préparer la transmission d'une vidéo et des audios.

Endpoint :

POST /api/reconnaissance/combinee

Champs multipart :

- seance_id
- video
- audios

La reconnaissance vocale et combinée seront intégrées
après la reconnaissance faciale.

## 9. Gestion des résultats IA

Les statuts proposés par le serveur sont :

- present
- a_verifier
- non_reconnu

Le professeur peut modifier les propositions.

Les étudiants non reconnus ne doivent pas être
automatiquement déclarés absents.

Le professeur doit trancher les statuts incertains
avant la validation définitive.

Endpoint de sauvegarde du brouillon :

PUT /api/seances/{id}/appel

Endpoint de validation définitive :

POST /api/absences/valider

Seuls les statuts present et absent sont acceptés
lors de la validation finale.

## 10. Gestion des erreurs

Prévoir les situations suivantes :

- Permission caméra refusée.
- Caméra indisponible.
- Échec de l'enregistrement.
- Vidéo invalide.
- Vidéo trop volumineuse.
- Erreur réseau.
- Backend indisponible.
- Service IA indisponible.
- Aucun visage détecté.

L'appel manuel doit rester disponible.

## 11. Gestion des médias temporaires

Supprimer les médias temporaires :

- Après un traitement réussi.
- Après une annulation.
- Après un nouvel enregistrement.
- Lorsque le média n'est plus nécessaire.

Ne pas conserver durablement les vidéos biométriques.

## 12. Limites du frontend

Flutter assure :

- La capture des médias.
- La communication avec FastAPI.
- L'affichage des propositions.
- La correction et la validation manuelle.

Le serveur assure :

- L'extraction des frames.
- La détection des visages.
- L'extraction des embeddings.
- La comparaison.
- La reconnaissance vocale.
- La fusion des résultats.

## 13. Tests

```bash
flutter analyze
flutter test
```

Vérifier :

- Les modèles JSON.
- L'authentification.
- Les repositories API.
- Les parcours des trois rôles.
- Le mode réel par défaut.
- Le mode simulation.
- Les permissions caméra.
- La capture vidéo.
- La transmission multipart.
- L'affichage des propositions.
- La validation finale.
- Le repli vers l'appel manuel.

## 14. Critères de validation

- L'application fonctionne en mode réel.
- Les fonctionnalités existantes restent disponibles.
- L'enrôlement facial conserve les photos individuelles.
- L'appel facial utilise une vidéo.
- Aucun algorithme IA n'est exécuté dans Flutter.
- Les résultats sont vérifiés par le professeur.
- Les tests sont exécutés avant la fusion.
