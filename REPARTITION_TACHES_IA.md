
# SmartAttendance — Répartition des tâches IA

## 1. Personne 1 — Traitement vidéo, détection et prétraitement des visages

**Technologies :** OpenCV et MTCNN (`facenet-pytorch`).

### Traitement vidéo

- Installer et configurer OpenCV et `facenet-pytorch`.
- Récupérer la vidéo de la salle envoyée par FastAPI.
- Vérifier que la vidéo est valide et exploitable.
- Lire la vidéo avec OpenCV VideoCapture.
- Extraire des images (frames) à intervalles réguliers.
- Limiter le nombre de frames pour éviter les traitements inutiles.
- Éliminer les frames floues ou de qualité insuffisante.
- Gérer les vidéos corrompues, vides ou non supportées.

### Détection et prétraitement facial

- Détecter tous les visages présents dans chaque frame avec MTCNN.
- Localiser, recadrer et préparer chaque visage.
- Vérifier la qualité des visages détectés.
- Convertir les visages au format attendu par FaceNet.
- Associer chaque visage à l'index de sa frame.
- Gérer les frames dans lesquelles aucun visage n'est détecté.
- Pour l'enrôlement, conserver le traitement des photos individuelles.
- Vérifier que chaque photo d'enrôlement contient exactement un visage.
- Appliquer le même prétraitement facial aux photos et aux frames vidéo.

**Livrable :** un module Python capable de recevoir une vidéo, d'en extraire des frames et de retourner les visages détectés et préparés pour FaceNet. Le module doit également accepter les photos individuelles d'enrôlement.

## 2. Personne 2 — Extraction des embeddings et enrôlement facial

**Technologies :** FaceNet, PyTorch et Firebase Cloud Firestore.

- Installer et configurer PyTorch.
- Charger le modèle pré-entraîné `InceptionResnetV1`.
- Transformer chaque visage préparé en embedding de 512 dimensions.
- Développer le processus d'enrôlement facial après la création du compte étudiant.
- Générer les embeddings de référence à partir des photos prises par l'administrateur.
- Associer les embeddings à l'identifiant de l'étudiant.
- Enregistrer les embeddings de référence de manière sécurisée dans Firestore via le backend FastAPI, après vérification du consentement.
- Utiliser le même modèle et le même prétraitement pour l'enrôlement et l'appel facial.
- Générer les embeddings temporaires des visages détectés dans les frames de la vidéo.
- Ne pas enregistrer les embeddings temporaires dans Firestore.

**Livrable :** un module d'extraction des embeddings et d'enrôlement facial permettant de stocker les références biométriques des étudiants.

## 3. Personne 3 — Reconnaissance et comparaison faciale

**Technologies :** Python et algorithmes de comparaison.

- Récupérer les embeddings de référence des étudiants actifs et enrôlés du groupe concerné par la séance.
- Recevoir les embeddings temporaires générés pendant l'appel facial.
- Comparer les embeddings à l'aide de la distance euclidienne.
- Déterminer et calibrer les seuils de reconnaissance à partir de tests.
- Identifier les étudiants reconnus et les visages inconnus.
- Éviter d'attribuer plusieurs visages au même étudiant dans une même frame.
- Fusionner les résultats obtenus à partir des différentes frames de la vidéo.
- Éviter de compter plusieurs fois un étudiant apparaissant dans plusieurs frames.
- Classer les résultats : présence proposée, à vérifier ou non reconnu.
- Ne pas déclarer automatiquement absent un étudiant non reconnu.
- Retourner les résultats conformément au contrat API.
- Tester la précision, les faux positifs et les faux négatifs.

**Livrable :** un moteur de comparaison proposant les identités et les catégories de reconnaissance, sans enregistrer les embeddings temporaires.

## 4. Personne 4 — Intégration IA et reconnaissance vocale

**Technologies :** FastAPI, SpeechBrain et ECAPA-TDNN.

### Intégration faciale (prioritaire)

- Intégrer les modules de traitement vidéo, de détection, d'extraction et de comparaison dans FastAPI.
- Charger les modèles IA au démarrage du serveur.
- Remplacer le service `IAIndisponible` par un service IA opérationnel.
- Connecter `POST /api/enrolement/visage` au processus d'enrôlement facial.
- Connecter `POST /api/reconnaissance` au processus de reconnaissance à partir d'une vidéo.
- Vérifier les autorisations, notamment l'accès du professeur à sa séance.
- Respecter les contrats API et Firestore.
- Transmettre les propositions de reconnaissance au client mobile.

### Reconnaissance vocale et mode combiné (après stabilisation du facial)

- Configurer SpeechBrain et le modèle ECAPA-TDNN.
- Prétraiter les enregistrements vocaux et extraire les embeddings vocaux.
- Développer l'enrôlement vocal et enregistrer les empreintes de référence.
- Comparer les empreintes vocales à l'aide de la similarité cosinus.
- Développer le mode combiné : reconnaissance faciale et vocale.
- Intégrer les services vocaux et combinés dans FastAPI.

**Livrable :** les modules IA intégrés au backend FastAPI, puis le service de reconnaissance vocale et combinée.

## 5. Les deux parcours de reconnaissance faciale

### Enrôlement — Administrateur

Création du compte
→ Capture des photos individuelles avec consentement
→ FastAPI
→ MTCNN
→ FaceNet
→ Enregistrement des embeddings de référence dans Firestore.

### Appel facial — Professeur

Sélection de la séance
→ Enregistrement d'une courte vidéo de la salle
→ Envoi de la vidéo à FastAPI
→ Extraction des frames avec OpenCV
→ Détection et préparation des visages avec MTCNN
→ Extraction des embeddings avec FaceNet
→ Comparaison avec les références Firestore du groupe
→ Fusion des résultats des différentes frames
→ Propositions de présence
→ Validation du professeur
→ Enregistrement des présences et absences.

Les vidéos, frames et photos ne sont pas destinées à être conservées.
Seuls les embeddings de référence issus de l'enrôlement sont persistés.
Les embeddings générés pendant l'appel restent temporaires.

## 6. Enchaînement des responsabilités

| Responsable | Entrée | Sortie |
|---|---|---|
| Personne 1 | Vidéo ou photo d'enrôlement | Visages préparés |
| Personne 2 | Visages préparés | Embeddings de 512 dimensions |
| Personne 3 | Embeddings temporaires et références | Propositions de reconnaissance |
| Personne 4 | Modules IA et requêtes API | Intégration FastAPI, voix et fusion |

## 7. Tâches complémentaires — Responsable non attribué

Ces tâches doivent être attribuées collectivement.

| Tâche | Responsable |
|---|---|
| Capture vidéo et envoi depuis Flutter | Non attribué |
| Adaptation du contrat API et des interfaces backend | Non attribué |
| Suppression des médias temporaires | Non attribué |
| Mise à jour du statut d'enrôlement | Non attribué |
| Connexion des résultats IA aux écrans Flutter | Non attribué |
| Validation réelle de l'appel facial | Non attribué |
| Tests complets des deux parcours | Non attribué |

### Détails

- [ ] Remplacer la capture de photos de la salle par la capture vidéo.
- [ ] Adapter le transport multipart/form-data entre Flutter et FastAPI.
- [ ] Supprimer les vidéos, frames, photos et embeddings temporaires après traitement, y compris en cas d'erreur.
- [ ] Mettre à jour `enrole_visage`, `enrole_visage_le` et les informations de consentement après un enrôlement réussi.
- [ ] Afficher les résultats réels de FastAPI dans `results_screen.dart`.
- [ ] Permettre au professeur de corriger et valider la liste complète des étudiants.
- [ ] Persister les résultats définitifs via `POST /api/absences/valider`.
- [ ] Tester les parcours complets, les autorisations et la gestion des erreurs.

## 8. Règles communes

- Aucun entraînement de modèle depuis zéro.
- Les traitements IA sont exécutés côté serveur.
- Les données biométriques doivent être protégées.
- Le consentement doit être vérifié avant le traitement biométrique.
- Les résultats IA restent des propositions.
- La validation finale appartient au professeur.
- L'appel manuel reste disponible.
- La reconnaissance faciale est prioritaire sur la voix et le mode combiné.
