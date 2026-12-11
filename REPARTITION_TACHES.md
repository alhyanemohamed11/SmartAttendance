# SmartAttendance — Répartition des tâches

> Document d'organisation du projet — FST Marrakech, Université Cadi Ayyad  
> Application mobile Flutter, backend FastAPI, Firebase Cloud Firestore et intégration IA/ML.

## 1. Objectif et organisation générale

Le développement de SmartAttendance est organisé en quatre grands lots de travail avant l'intégration effective de l'intelligence artificielle :

- **P1 — Frontend mobile :** interfaces Flutter, navigation et intégration côté application.
- **P2 — API FastAPI :** mise en place de l'API, authentification des requêtes et contrats de communication.
- **P3 — Fonctionnalités métier backend :** règles métier et traitements nécessaires aux fonctionnalités sans IA.
- **P4 — Firebase et données :** configuration Firebase, Firestore, règles de sécurité, index et données initiales.

Les quatre lots doivent respecter les contrats communs du projet, notamment `docs/CONTRAT_FIRESTORE.md` et `docs/CONTRAT_API.md`. Toute modification de ces contrats doit être discutée et validée collectivement avant son implémentation.

L'IA est abordée dans une étape ultérieure. Avant cette étape, l'application doit pouvoir fonctionner avec le parcours manuel et les données persistées.

## 2. Répartition des tâches avant l'IA

### P1 — Personne 1 : Frontend mobile (Flutter)

**Périmètre :** dossier `mobile/`.

- Compléter les interfaces de gestion manquantes :
  - création d'une séance : module, groupe, date, heures et salle ;
  - ajout d'un module ;
  - ajout d'un groupe et d'une filière ;
  - ajout d'une affectation : professeur, module et groupe ;
  - vue administrateur de gestion des séances ;
  - formulaire d'ajout d'étudiant : matricule et groupe.
- Compléter l'authentification et la gestion de la session côté mobile.
- Intégrer les repositories API et les providers Riverpod.
- Connecter les écrans aux fonctionnalités réelles sans supprimer les interfaces existantes.
- Gérer les états de chargement, de succès et d'erreur.
- Préparer les écrans et la capture caméra nécessaires à l'intégration IA ultérieure, sans développer la reconnaissance.
- Ajouter les tests et la documentation relevant du mobile.

**Livrable attendu :** une application Flutter dont les parcours prévus sont intégrés aux services disponibles, tout en conservant le design et les fonctionnalités existants.

### P2 — Personne 2 : API FastAPI

**Périmètre :** structure et exposition des endpoints FastAPI.

- Mettre en place l'application FastAPI et son démarrage.
- Organiser les routeurs et les endpoints selon `docs/CONTRAT_API.md`.
- Définir et appliquer les schémas de requête et de réponse avec Pydantic.
- Mettre en place la vérification des jetons transmis par le client.
- Appliquer les contrôles d'accès et de rôles au niveau des routes, en coordination avec P3.
- Uniformiser les réponses d'erreur au format `{code, message}`.
- Configurer CORS, les délais et la journalisation nécessaires.
- Préparer les tests des endpoints et la documentation de l'API.

**Livrable attendu :** une API FastAPI structurée, documentée et conforme au contrat API.

### P3 — Personne 3 : Fonctionnalités métier backend

**Périmètre :** logique applicative et règles métier côté serveur.

- Développer les traitements métier nécessaires aux utilisateurs et à leurs rôles.
- Gérer les opérations liées aux étudiants, modules, groupes, filières et affectations.
- Gérer la création et la consultation des séances.
- Développer l'enregistrement des présences manuelles.
- Prévoir la validation finale des présences par le professeur.
- Développer la consultation de l'historique.
- Gérer le dépôt et le traitement des réclamations.
- Préparer les opérations liées aux notifications.
- Vérifier les autorisations : un professeur accède à ses séances et un étudiant à ses propres données.
- Ajouter les tests métier correspondants.

**Livrable attendu :** les services métier nécessaires au fonctionnement des parcours sans IA, accessibles à travers les endpoints définis.

### P4 — Personne 4 : Firebase et base de données

**Périmètre :** Firebase Cloud Firestore et configuration des données.

- Créer et configurer le projet Firebase.
- Configurer Firebase Authentication selon l'organisation retenue pour l'authentification.
- Configurer Cloud Firestore.
- Définir les collections et les champs conformément à `docs/CONTRAT_FIRESTORE.md`.
- Préparer `firestore.rules` et `firestore.indexes.json`.
- Ajouter les fichiers de configuration d'exemple nécessaires (`*.example`).
- Rédiger `docs/SETUP_FIREBASE.md`.
- Préparer `backend/scripts/seed.py` pour initialiser les données de démonstration.
- Configurer l'accès serveur à Firestore avec Firebase Admin SDK, en coordination avec P2 et P3.
- Vérifier les règles d'accès, les index et la cohérence des données.

**Livrable attendu :** une base Firestore configurée, documentée et accessible au backend selon les contrats et les règles de sécurité du projet.

## 3. Travail restant avant l'intégration IA

Les éléments suivants constituent le périmètre fonctionnel à couvrir avant de commencer la reconnaissance :

### P1 — Interfaces

- Création de séance : module, groupe, date, heures et salle.
- Ajout de module.
- Ajout de groupe et de filière.
- Ajout d'affectation professeur/module/groupe.
- Vue administrateur de gestion des séances.
- Compléter l'ajout d'étudiant (matricule et groupe) dans `user_form_screen`.
- Ne pas considérer `groupes_modules_screen` comme une interface de gestion complète : elle est actuellement en lecture seule.

### P2 — Firebase

- Dépendances Flutter `firebase_core` et `firebase_auth`.
- Initialisation Firebase côté mobile.
- Configuration du plugin Gradle conditionnel.
- `firestore.rules`.
- `firestore.indexes.json`.
- Les trois fichiers de configuration `*.example` prévus par le projet.
- `docs/SETUP_FIREBASE.md`.
- `backend/scripts/seed.py`.

### P3 — Fonctionnalités réelles sans IA

- Persistance des étudiants, modules et séances.
- Enregistrement de l'appel manuel.
- Validation de l'appel par le professeur.
- Historique des présences.
- Réclamations : dépôt par l'étudiant et traitement par l'administrateur.
- Notifications.
- Remplacement progressif des `Fake...Repository` par des repositories connectés aux services réels, en conservant `USE_MOCK` pour le mode de démonstration et les tests.

### P4 — Backend et intégration des services

- Structure complète du dossier `backend/` : routeurs, schémas, services et configuration.
- Vérification des jetons et gestion des rôles.
- Gestion uniforme des erreurs `{code, message}`.
- CORS et journalisation.
- Connexion à Firebase Admin SDK et accès à Firestore.
- Côté mobile, intégration de Dio, intercepteur Bearer et `flutter_secure_storage`.
- Configuration des délais de requête et gestion des états Riverpod.

## 4. Préparation IA — Répartition entre quatre personnes

Cette partie commence après la stabilisation du socle applicatif, du backend, de Firebase et de l'appel manuel. Elle est organisée en quatre responsabilités complémentaires.

### IA — Personne 1 : Détection et prétraitement des visages

**Technologies :** OpenCV et MTCNN via `facenet-pytorch`.

- Étudier et installer OpenCV et `facenet-pytorch`.
- Récupérer les images envoyées par FastAPI.
- Détecter les visages présents dans les images avec MTCNN.
- Localiser et recadrer chaque visage détecté.
- Aligner les visages et vérifier leur qualité.
- Gérer les cas où aucun visage ou plusieurs visages sont détectés.

**Livrable :** un module Python capable de recevoir une image et de retourner les visages détectés, recadrés et alignés.

### IA — Personne 2 : Extraction des embeddings et enrôlement facial

**Technologies :** FaceNet et PyTorch.

- Étudier le fonctionnement des embeddings faciaux.
- Installer et configurer PyTorch.
- Charger le modèle pré-entraîné `InceptionResnetV1`.
- Transformer un visage préparé en embedding de 512 dimensions.
- Développer le processus d'enrôlement facial des étudiants.
- Générer les embeddings de référence à partir des photos des étudiants.
- Associer chaque embedding à l'identifiant de l'étudiant.
- Enregistrer les embeddings de manière sécurisée dans Firebase Firestore via FastAPI.

**Livrable :** un module Python qui génère les embeddings faciaux et permet d'enregistrer les références biométriques des étudiants.

### IA — Personne 3 : Reconnaissance et comparaison faciale

**Technologies :** Python et algorithmes de comparaison.

- Récupérer les embeddings de référence des étudiants du groupe concerné par la séance.
- Recevoir les embeddings des nouveaux visages extraits pendant la séance.
- Comparer les embeddings à l'aide de la distance euclidienne.
- Déterminer et calibrer les seuils de reconnaissance à partir de tests.
- Identifier les étudiants reconnus et les visages inconnus.
- Éviter d'attribuer plusieurs visages au même étudiant.
- Fusionner les résultats obtenus à partir de plusieurs photos.
- Classer les résultats : présence proposée, à vérifier ou non reconnu.
- Tester la précision, les faux positifs et les faux négatifs.

**Livrable :** un moteur de comparaison qui propose les identités et leur catégorie de résultat.

### IA — Personne 4 : Reconnaissance vocale et intégration IA

**Technologies :** SpeechBrain, ECAPA-TDNN et FastAPI.

- Étudier le fonctionnement de la reconnaissance du locuteur.
- Configurer SpeechBrain et le modèle ECAPA-TDNN.
- Prétraiter les enregistrements vocaux.
- Développer l'extraction des embeddings vocaux.
- Mettre en place l'enrôlement vocal et enregistrer les empreintes vocales.
- Comparer les empreintes vocales à l'aide de la similarité cosinus.
- Développer le mode combiné : reconnaissance faciale et reconnaissance vocale.
- Intégrer les modules IA dans FastAPI.
- Transmettre les résultats au professeur pour vérification et validation.

**Livrable :** un module de reconnaissance vocale et l'intégration des résultats IA dans le backend.

## 5. Enchaînement des responsabilités IA

| Ordre | Responsable | Résultat transmis |
|---|---|---|
| 1 | IA — Personne 1 : Détection | Visages détectés, recadrés et alignés |
| 2 | IA — Personne 2 : Embeddings | Embeddings faciaux des références et des nouveaux visages |
| 3 | IA — Personne 3 : Comparaison | Identités proposées et catégories : présent, à vérifier ou non reconnu |
| 4 | IA — Personne 4 : Voix et intégration | Résultats combinés intégrés au backend et transmis au professeur |

## 6. Règles communes et dépendances

1. Les contrats `docs/CONTRAT_API.md` et `docs/CONTRAT_FIRESTORE.md` sont la référence commune.
2. Les modifications de contrats doivent être discutées et validées avant d'être appliquées.
3. Les responsabilités sont séparées par périmètre, mais les intégrations entre mobile, API, logique métier et Firestore nécessitent une coordination.
4. Les données biométriques doivent être protégées ; leur collecte nécessite le consentement prévu par le projet.
5. Les résultats IA sont des propositions. Le professeur vérifie et valide la liste finale.
6. L'appel manuel doit rester disponible, notamment si le service IA est indisponible.
7. La reconnaissance faciale est prioritaire ; la reconnaissance vocale et le mode combiné viennent ensuite.

## 7. Ordre général de réalisation

1. Compléter les interfaces et le socle mobile.
2. Configurer Firebase et Firestore.
3. Développer les fonctionnalités métier sans IA.
4. Développer et connecter l'API FastAPI.
5. Vérifier le parcours complet de l'appel manuel, de la persistance et de la validation.
6. Préparer les contrats et les stubs IA.
7. Développer les modules IA selon les quatre responsabilités définies.
8. Intégrer, tester et documenter le système complet.

---

*Projet SmartAttendance — Répartition des tâches*
