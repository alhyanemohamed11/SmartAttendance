
# SmartAttendance — Répartition des tâches

> FST Marrakech — Université Cadi Ayyad
> Flutter, FastAPI, Firebase Cloud Firestore et IA/ML.

## 1. Organisation générale

Le développement est organisé en quatre lots avant
l'intégration effective de l'intelligence artificielle :

- P1 : Frontend mobile.
- P2 : API FastAPI.
- P3 : Fonctionnalités métier backend.
- P4 : Firebase et données.

Les contrats CONTRAT_API.md et CONTRAT_FIRESTORE.md
constituent les références communes du projet.

L'appel manuel doit fonctionner indépendamment de l'IA.

## 2. Répartition des tâches avant l'IA

### P1 — Personne 1 : Frontend mobile

Technologie : Flutter et Dart.

- Développer les interfaces administrateur, professeur et étudiant.
- Compléter les formulaires de gestion des séances.
- Gérer les modules, groupes, filières et affectations.
- Compléter les formulaires de gestion des étudiants.
- Intégrer l'authentification et la gestion des sessions.
- Connecter les repositories API et les providers Riverpod.
- Gérer les états de chargement et les erreurs.
- Préserver le design et la navigation existants.
- Préparer la capture des photos d'enrôlement.
- Préparer la capture vidéo pour l'appel facial.
- Préparer la transmission multipart des médias.
- Ajouter les tests et la documentation mobile.

Livrable : application Flutter connectée aux services réels.

### P2 — Personne 2 : API FastAPI

- Configurer FastAPI et Uvicorn.
- Organiser les routeurs selon CONTRAT_API.md.
- Définir les schémas Pydantic.
- Vérifier les jetons Firebase.
- Appliquer les contrôles d'accès et de rôles.
- Uniformiser les réponses d'erreur.
- Configurer CORS et la journalisation.
- Préparer les endpoints IA.
- Préparer les tests de conformité.

Livrable : API FastAPI conforme au contrat.

### P3 — Personne 3 : Fonctionnalités métier backend

- Gérer les utilisateurs et leurs rôles.
- Gérer les étudiants, modules, groupes et filières.
- Gérer les affectations.
- Gérer la création et la consultation des séances.
- Développer l'appel manuel.
- Développer la validation finale des présences.
- Développer l'historique.
- Gérer les réclamations.
- Gérer les notifications.
- Vérifier les autorisations métier.
- Ajouter les tests correspondants.

Livrable : services métier accessibles depuis FastAPI.

### P4 — Personne 4 : Firebase et données

- Configurer le projet Firebase.
- Configurer Firebase Authentication.
- Configurer Cloud Firestore.
- Respecter CONTRAT_FIRESTORE.md.
- Préparer firestore.rules.
- Préparer firestore.indexes.json.
- Préparer les fichiers de configuration d'exemple.
- Documenter la configuration Firebase.
- Préparer backend/scripts/seed.py.
- Configurer Firebase Admin SDK.
- Vérifier les règles d'accès et les index.

Livrable : base Firestore sécurisée et documentée.

## 3. Préparation technique avant le développement IA

### Mobile

- Activer le mode réel par défaut.
- Conserver le mode simulation pour les tests.
- Préparer la capture vidéo.
- Conserver les photos individuelles pour l'enrôlement.
- Gérer les permissions caméra.
- Préparer la transmission multipart avec Dio.
- Préparer l'affichage des propositions IA.
- Permettre la correction manuelle des résultats.
- Supprimer les médias temporaires après utilisation.

### Backend

- Adapter les endpoints de reconnaissance pour recevoir une vidéo.
- Conserver les endpoints d'enrôlement par photos.
- Vérifier les fichiers reçus.
- Vérifier les droits sur les séances.
- Préparer les interfaces communes des modules IA.
- Préparer les modules et les services factices.
- Retourner une erreur 503 si le moteur IA est indisponible.
- Préserver le fonctionnement de l'appel manuel.
- Adapter les tests API.

### Documentation

- Actualiser CONTRAT_API.md.
- Actualiser CONTRAT_IA.md.
- Actualiser REPARTITION_TACHES_IA.md.
- Actualiser les guides de lancement.
- Actualiser les scénarios de tests.

Ces adaptations constituent le socle commun à préparer
avant le développement des algorithmes IA.

## 4. Répartition des tâches IA

### IA — Personne 1 : Traitement vidéo, détection et prétraitement

Technologies : OpenCV et MTCNN via facenet-pytorch.

- Étudier et installer OpenCV et facenet-pytorch.
- Récupérer la vidéo transmise par FastAPI.
- Vérifier que la vidéo est exploitable.
- Lire la vidéo avec OpenCV.
- Extraire les frames à intervalles réguliers.
- Limiter le nombre de frames analysées.
- Détecter les visages présents dans chaque frame.
- Localiser et recadrer chaque visage.
- Aligner les visages et vérifier leur qualité.
- Préparer les visages pour FaceNet.
- Gérer les vidéos invalides.
- Gérer les frames ne contenant aucun visage.
- Conserver le traitement des photos individuelles
  pour l'enrôlement.
- Vérifier qu'une photo d'enrôlement contient
  exactement un visage.

Livrable : un module Python capable d'extraire les
frames d'une vidéo et de retourner les visages détectés,
recadrés et alignés.

### IA — Personne 2 : Extraction des embeddings et enrôlement facial

Technologies : FaceNet et PyTorch.

- Étudier le fonctionnement des embeddings faciaux.
- Installer et configurer PyTorch.
- Charger le modèle pré-entraîné InceptionResnetV1.
- Transformer un visage préparé en embedding
  de 512 dimensions.
- Développer le processus d'enrôlement facial.
- Générer les embeddings de référence à partir
  des photos des étudiants.
- Associer chaque embedding à l'identifiant de l'étudiant.
- Enregistrer les embeddings de manière sécurisée
  dans Firebase Firestore via FastAPI.

Livrable : un module Python qui génère les embeddings
faciaux et enregistre les références biométriques.

### IA — Personne 3 : Reconnaissance et comparaison faciale

Technologies : Python et algorithmes de comparaison.

- Récupérer les embeddings de référence des étudiants
  du groupe concerné par la séance.
- Recevoir les embeddings des nouveaux visages.
- Comparer les embeddings avec la distance euclidienne.
- Déterminer et calibrer les seuils de reconnaissance.
- Identifier les étudiants reconnus et les visages inconnus.
- Éviter d'attribuer plusieurs visages au même étudiant.
- Fusionner les résultats obtenus à partir
  de plusieurs frames.
- Classer les résultats : présent, à vérifier
  ou non reconnu.
- Tester la précision, les faux positifs et les faux négatifs.

Livrable : un moteur de comparaison proposant
les identités et leur catégorie de résultat.

### IA — Personne 4 : Intégration IA et reconnaissance vocale

Technologies : SpeechBrain, ECAPA-TDNN et FastAPI.

- Étudier le fonctionnement de la reconnaissance du locuteur.
- Configurer SpeechBrain et le modèle ECAPA-TDNN.
- Prétraiter les enregistrements vocaux.
- Développer l'extraction des embeddings vocaux.
- Mettre en place l'enrôlement vocal.
- Enregistrer les empreintes vocales.
- Comparer les empreintes vocales avec la similarité cosinus.
- Développer le mode combiné : visage et voix.
- Intégrer les modules IA dans FastAPI.
- Transmettre les résultats au professeur pour vérification
  et validation.

Livrable : un module de reconnaissance vocale
et l'intégration des résultats IA dans le backend.

## 5. Enchaînement des responsabilités IA

| Ordre | Responsable | Résultat |
|---|---|---|
| 1 | Personne 1 | Frames et visages préparés |
| 2 | Personne 2 | Embeddings faciaux |
| 3 | Personne 3 | Identités et propositions |
| 4 | Personne 4 | Intégration IA et reconnaissance vocale |

## 6. Pipeline facial

### Enrôlement

Photos individuelles
→ MTCNN
→ FaceNet
→ Embedding de référence
→ Firestore

### Reconnaissance

Vidéo de la salle
→ OpenCV
→ Extraction des frames
→ MTCNN
→ FaceNet
→ Comparaison avec les références
→ Fusion des observations
→ Propositions
→ Validation du professeur
→ Firestore

## 7. Règles communes

- Respecter les contrats API, Firestore et IA.
- Valider collectivement les modifications des contrats.
- Protéger les données biométriques.
- Vérifier le consentement biométrique.
- Ne pas conserver durablement les vidéos et les photos.
- Ne jamais transmettre les embeddings au mobile.
- Ne jamais déclarer automatiquement un étudiant absent.
- Le professeur valide définitivement l'appel.
- L'appel manuel reste toujours disponible.
- La reconnaissance faciale est prioritaire.
- La reconnaissance vocale et combinée viennent ensuite.

## 8. Ordre général de réalisation

1. Consolider les interfaces et le socle mobile.
2. Configurer Firebase et Firestore.
3. Développer les fonctionnalités métier.
4. Développer et connecter FastAPI.
5. Vérifier le parcours complet de l'appel manuel.
6. Préparer la capture vidéo et les contrats IA.
7. Préparer les interfaces et les stubs IA.
8. Développer les quatre modules IA.
9. Intégrer les modules.
10. Tester et documenter le système complet.
