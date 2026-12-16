# SmartAttendance — Répartition des tâches IA

**Version 2.2 — Services facial et vocal indépendants (mise à jour des responsabilités Flutter)**

Branche de préparation : `feature/ia-video-preparation`. Contrat de référence : `CONTRAT_IA.md` v2.2.

## 1. Personne 1 — Traitement vidéo, détection et prétraitement facial

**Technologies :** OpenCV, MTCNN (`facenet-pytorch`).

**Fichiers :** `backend/app/ai/video.py`, `backend/app/ai/detection.py`.

### Traitement vidéo

- Configurer OpenCV et facenet-pytorch.
- Recevoir les octets de la vidéo MP4 transmis par le service facial.
- Vérifier le format réel, la durée, la taille, les dimensions et la validité du décodage.
- Extraire les frames avec VideoCapture (15 secondes maximum, intervalle indicatif de 1 seconde, 15 frames maximum, 30 Mio maximum).
- Limiter la mémoire et le temps de décodage ; écarter les frames inutilisables.
- Libérer VideoCapture et supprimer les fichiers temporaires même en cas d'erreur.

### Détection et prétraitement

- Détecter tous les visages de chaque frame avec MTCNN.
- Convertir BGR vers RGB, respecter l'orientation, recadrer et vérifier la qualité.
- Retourner des objets Visage avec index de frame, bounding box, probabilité de détection et tenseur CPU float32 (3, 160, 160).
- Standardiser les pixels une seule fois.
- Conserver la détection sur photos individuelles d'enrôlement ; chaque photo doit contenir exactement un visage exploitable.
- Gérer les vidéos invalides, les frames sans visage et les photos invalides.

**Interfaces :** `extraire_frames`, `detecter`, `detecter_frame` selon le contrat.

**Tests :** MP4 valide/invalide, limites, plusieurs visages, aucun visage, qualité, orientation, nettoyage.

**Livrable :** modules vidéo et détection testés, compatibles avec les entrées FaceNet de la personne 2.

## 2. Personne 2 — Embeddings et enrôlement facial

**Technologies :** FaceNet, PyTorch, Firebase Cloud Firestore.

**Fichiers :** `backend/app/ai/embeddings.py`, `backend/app/ai/enrolement.py`.

- Charger InceptionResnetV1 pré-entraîné VGGFace2 une seule fois par processus, en mode eval et sans gradients.
- Générer un embedding float32 de 512 dimensions normalisé L2 pour chaque visage préparé.
- Conserver les index et l'ordre des observations ; rejeter les valeurs invalides.
- Générer la référence d'enrôlement par moyenne normalisée des embeddings des photos individuelles.
- Vérifier la cohérence des échantillons et utiliser le même modèle et prétraitement pendant l'appel.
- Développer la persistance sécurisée de la référence dans `etudiants/{uid}` avec la personne 3 pour son raccordement API.
- Vérifier l'identité, le rôle, l'activité et le consentement avant l'écriture définitive.
- Mettre à jour atomiquement `embedding_visage`, `enrole_visage`, `enrole_visage_le`, les informations de consentement et le journal.
- Prévoir ré-enrôlement et révocation ; ne jamais écraser une référence valide avec une référence invalide.
- Ne pas conserver les photos ni les embeddings temporaires d'appel.

**Interfaces :** `extraire`, `reference`, `preparer_reference` selon le contrat.

**Tests :** dimension, normalisation, agrégation, consentement, absence d'écriture partielle, persistance Firestore.

**Livrable :** extraction des embeddings et enrôlement facial fonctionnels, avec persistance vérifiée.

## 3. Personne 3 — Reconnaissance faciale et intégration FastAPI et Flutter du facial

**Technologies :** Python, NumPy, SciPy, FastAPI, Firebase Admin SDK, Flutter, Dart, Dio.

**Fichiers :** `backend/app/ai/reconnaissance.py`, `backend/app/ai/service_visage.py`.

### Comparaison faciale

- Recevoir les embeddings temporaires et les références valides et consenties du groupe.
- Calculer la distance euclidienne entre embeddings normalisés.
- Appliquer les seuils faciaux transmis par ServiceVisage (valeurs initiales 0,90 et 1,10, à calibrer).
- Associer au maximum un étudiant par visage et un visage par étudiant dans chaque frame ; permettre la non-affectation.
- Fusionner les observations des différentes frames par UID, éliminer les doublons et traiter les ambiguïtés.
- Retourner une proposition par étudiant actif du groupe, y compris les non enrôlés.
- Utiliser uniquement les statuts `present`, `a_verifier`, `non_reconnu` ; ne jamais produire automatiquement `absent`.
- Calibrer les seuils et mesurer précision, rappel, faux positifs et faux négatifs sur des données consenties.

### Intégration faciale

- Implémenter ServiceVisage : `enroler_visage` (avec personne 2) et `reconnaitre`.
- Vérifier les droits, le consentement, l'accès du professeur à la séance et son état non validé.
- Charger les étudiants du groupe, leurs références et les paramètres faciaux existants.
- Transmettre les seuils à `comparer` ; garder `reconnaissance.py` indépendant de Firestore.
- Orchestrer extraction vidéo, détection, embeddings et comparaison.
- Raccorder les routes existantes `POST /api/enrolement/visage` et `POST /api/reconnaissance` via la façade ServiceIA.
- Retourner EnrolementOut ou ReconnaissanceOut conformément au contrat ; ne pas enregistrer les absences lors de la reconnaissance.
- Garantir le nettoyage des médias et la gestion des erreurs ; retourner 503 si le moteur est indisponible.

### Finalisation de l'enrôlement facial dans Flutter

Responsable : personne 3, en coordination avec la personne 2.

- Réutiliser la capture, la compression et l'envoi multipart des photos existants.
- Exploiter la réponse réelle de `POST /api/enrolement/visage` et vérifier l'identifiant étudiant et le statut `enrole`.
- Actualiser le statut dans Flutter uniquement après succès réel de la persistance Firestore.
- Afficher les erreurs du backend, permettre une nouvelle tentative et vérifier le nettoyage des photos temporaires.
- Tester le parcours complet Flutter → FastAPI → IA → Firestore → Flutter.

**Fichiers Flutter concernés :**

- `mobile/lib/core/camera/f9_capture_screen.dart`
- `mobile/lib/core/camera/f9_camera.dart`
- `mobile/lib/features/admin/presentation/enrolement_screen.dart`

La personne 2 reste responsable de la référence et de sa persistance ; la personne 1 reste responsable de la détection.

**Tests :** bornes des seuils, inconnus, doublons, ambiguïtés, références invalides, autorisations, séance clôturée, réponse API et nettoyage. Enrôlement Flutter : confirmation après persistance, actualisation du statut, erreurs et nouvelle tentative.

**Livrable :** pipeline facial intégré à FastAPI, indépendant du service vocal, et parcours d'enrôlement facial raccordé à Flutter.

## 4. Personne 4 — Reconnaissance vocale et intégration FastAPI du vocal

**Technologies :** SpeechBrain, ECAPA-TDNN, Silero VAD, PyTorch, FastAPI, Firebase.

**Fichiers :** `backend/app/ai/voix.py`, `backend/app/ai/service_voix.py`.

- Configurer les dépendances et le modèle pré-entraîné ECAPA-TDNN (`speechbrain/spkrec-ecapa-voxceleb`).
- Prétraiter les audios en mono 16 kHz et détecter les segments de parole avec VAD.
- Extraire des embeddings vocaux de 192 dimensions normalisés L2.
- Développer l'enrôlement vocal avec consentement et enregistrer les références dans `empreintes_voix` conformément au contrat Firestore.
- Comparer les embeddings par similarité cosinus ; calibrer les seuils indicatifs 0,75 et 0,55.
- Implémenter ServiceVoix : `enroler_voix` et `reconnaitre_voix`.
- Vérifier les droits, la séance, le consentement, charger les références et paramètres vocaux.
- Raccorder `POST /api/enrolement/voix` et `POST /api/reconnaissance/voix` via ServiceIA.
- Retourner les propositions conformément au contrat, sans absence automatique.
- Supprimer les audios temporaires et ne pas conserver les enregistrements bruts.
- Gérer les erreurs et l'indisponibilité 503 du service vocal.

**Interfaces :** `extraire_embedding`, `comparer_voix` et méthodes ServiceVoix selon le contrat.

**Tests :** audio invalide, absence de parole, dimensions, similarité, consentement, persistance, autorisations, nettoyage et réponses API.

**Livrable :** service vocal opérationnel et indépendant du facial. La personne 4 n'est responsable ni de la détection faciale, ni des embeddings faciaux, ni de la comparaison faciale, ni de l'intégration du pipeline facial. Elle peut commencer sans attendre la fin du facial.

## 5. Parcours de reconnaissance

### Enrôlement facial — Administrateur

Création du compte → consentement → photos individuelles → FastAPI → ServiceVisage → MTCNN → FaceNet → référence Firestore → réponse API → actualisation Flutter.

### Appel facial — Professeur

Séance → courte vidéo → FastAPI → ServiceVisage → frames OpenCV → MTCNN → FaceNet → comparaison avec les références du groupe → fusion multi-frames → propositions → validation explicite du professeur → présences et absences Firestore.

### Parcours vocal

Enrôlement : consentement → audio individuel → ServiceVoix → VAD → ECAPA-TDNN → référence Firestore.

Appel : séance → audios → ServiceVoix → VAD → ECAPA-TDNN → comparaison cosinus → propositions → validation du professeur.

Seules les références biométriques consenties sont persistées ; les médias et embeddings temporaires ne sont pas conservés.

## 6. Enchaînement des responsabilités et fichiers

| Responsable | Entrée | Sortie |
|---|---|---|
| Personne 1 | Vidéo ou photo | Visages préparés |
| Personne 2 | Visages préparés | Embeddings 512D et références persistées |
| Personne 3 | Vidéo, observations, références et paramètres ; réponse d'enrôlement | Propositions faciales via FastAPI et statut d'enrôlement actualisé dans Flutter |
| Personne 4 | Audio, références et paramètres vocaux | Propositions vocales via FastAPI |

| Fichier sous `backend/app/ai/` | Responsable |
|---|---|
| `types.py` | Commun |
| `video.py`, `detection.py` | Personne 1 |
| `embeddings.py`, `enrolement.py` | Personne 2 |
| `reconnaissance.py`, `service_visage.py` | Personne 3 |
| `voix.py`, `service_voix.py` | Personne 4 |
| `service.py` | Commun : délégation et raccordement |
| `fusion.py` | Personnes 3 et 4, ultérieurement |

## 7. Tâches complémentaires et intégration commune

| Tâche | Responsable proposé |
|---|---|
| Capture vidéo et envoi Flutter | À attribuer collectivement |
| Contrat API, interfaces, façade ServiceIA et raccordement dans main.py | Collectif |
| Nettoyage des fichiers vidéo et frames | Personne 1, contrôle d'intégration personne 3 |
| Nettoyage des photos | Personnes 2 et 3 |
| Actualisation du statut d'enrôlement facial dans Flutter | Personne 3, en coordination avec la personne 2 |
| Nettoyage des audios et statut d'enrôlement vocal | Personne 4 |
| Résultats Flutter et validation réelle de l'appel | À attribuer collectivement |
| Tests de bout en bout | Collectif, chaque personne teste son module |
| Fusion visage/voix | Personnes 3 et 4 après validation des deux services |

La façade `ServiceIA` délègue les appels faciaux à `ServiceVisage` et les appels vocaux à `ServiceVoix`. Les signatures publiques restent inchangées. Les services non disponibles retournent HTTP 503 ; le mode manuel reste utilisable. Le mode combiné reste indisponible jusqu'à son développement collectif. Ne pas moyenner directement une distance euclidienne et une similarité cosinus.

Avant fusion Git : vérifier les imports Python, les tests unitaires et API, la compilation Flutter, le raccordement des résultats, la validation explicite et la non-régression de l'appel manuel.

## 8. Règles communes

- Aucun entraînement de modèle depuis zéro ; traitements IA côté serveur.
- Consentement, contrôle des rôles, protection des références, HTTPS en utilisation réelle et alternative manuelle.
- Aucun média brut ni embedding temporaire conservé ou publié sur GitHub.
- Aucun résultat fictif présenté comme réel.
- La décision définitive appartient au professeur.
- Le facial est prioritaire pour la livraison, mais le vocal peut être développé en parallèle.
- Respecter les signatures du contrat v2.2 ; toute modification commune doit être validée collectivement.
- Les responsabilités complémentaires proposées et le mode combiné restent à valider par l'équipe.

Les modules et services décrits sont des livrables cibles : la présence de squelettes ne signifie pas que les algorithmes ou leur intégration sont opérationnels.
