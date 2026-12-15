# SmartAttendance — Répartition des tâches IA

## 1. Personne 1 — Détection et prétraitement des visages

**Technologies :** OpenCV et MTCNN (`facenet-pytorch`).

- Installer et configurer OpenCV et `facenet-pytorch`.
- Récupérer les images envoyées par FastAPI.
- Détecter, localiser, recadrer et aligner les visages.
- Vérifier la qualité des visages détectés.
- Pour l'enrôlement, vérifier que chaque photo contient exactement un visage.
- Pour l'appel facial, détecter tous les visages présents dans chaque photo.
- Gérer les images invalides et les cas où aucun visage n'est détecté.

**Livrable :** un module Python retournant les visages détectés, recadrés et alignés.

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
- Générer les embeddings temporaires des visages détectés pendant l'appel, sans les enregistrer dans Firestore.

**Livrable :** un module d'extraction des embeddings et d'enrôlement facial permettant de stocker les références biométriques des étudiants.

## 3. Personne 3 — Reconnaissance et comparaison faciale

**Technologies :** Python et algorithmes de comparaison.

- Récupérer les embeddings de référence des étudiants actifs et enrôlés du groupe concerné par la séance.
- Recevoir les embeddings temporaires générés pendant l'appel facial.
- Comparer les embeddings à l'aide de la distance euclidienne.
- Déterminer et calibrer les seuils de reconnaissance à partir de tests.
- Identifier les étudiants reconnus et les visages inconnus.
- Éviter les doublons et fusionner les résultats de plusieurs photos.
- Classer les résultats : présence proposée, à vérifier ou non reconnu.
- Ne pas déclarer automatiquement absent un étudiant non reconnu.
- Retourner les résultats conformément au contrat API.
- Tester la précision, les faux positifs et les faux négatifs.

**Livrable :** un moteur de comparaison proposant les identités et les catégories de reconnaissance, sans enregistrer les embeddings temporaires.

## 4. Personne 4 — Intégration IA et reconnaissance vocale

**Technologies :** FastAPI, SpeechBrain et ECAPA-TDNN.

### Intégration faciale (prioritaire)

- Intégrer les modules de détection, d'extraction et de comparaison dans FastAPI.
- Charger les modèles IA au démarrage du serveur.
- Remplacer le service `IAIndisponible` par un service IA opérationnel.
- Connecter `POST /api/enrolement/visage` au processus d'enrôlement facial.
- Connecter `POST /api/reconnaissance` au processus de reconnaissance faciale.
- Vérifier les autorisations, notamment l'accès du professeur à sa séance.
- Respecter les contrats API et Firestore et transmettre les propositions de reconnaissance au client mobile.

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

Création du compte → Capture des photos avec consentement → FastAPI → MTCNN → FaceNet → Enregistrement des embeddings de référence dans Firestore.

### Appel facial — Professeur

Capture des photos de la salle → FastAPI → MTCNN → FaceNet → Embeddings temporaires → Comparaison avec les références Firestore du groupe → Propositions → Validation du professeur → Enregistrement des présences et absences.

Les photos ne sont pas destinées à être conservées. Seuls les embeddings de référence issus de l'enrôlement sont persistés ; les embeddings de l'appel restent temporaires.

## 6. Tâches complémentaires — Responsable non attribué

Ces tâches doivent être attribuées ultérieurement par l'équipe. Elles ne sont affectées à aucune des quatre personnes dans cette répartition.

| Tâche | Responsable | État identifié |
| --- | --- | --- |
| Suppression des photos temporaires | Non attribué | Manquant |
| Mise à jour du statut d'enrôlement | Non attribué | Manquant |
| Connexion des résultats IA aux écrans Flutter | Non attribué | Incomplet |
| Validation réelle de l'appel facial | Non attribué | Incomplet |
| Tests complets des deux parcours | Non attribué | Incomplet |

### Détails des tâches

- [ ] **Suppression des photos temporaires :** garantir le nettoyage côté mobile et serveur après traitement, y compris en cas d'erreur ; ne pas persister les photos ni les embeddings temporaires de l'appel.
- [ ] **Mise à jour du statut d'enrôlement :** mettre à jour `enrole_visage`, `enrole_visage_le` et les informations de consentement conformément au contrat Firestore, après enregistrement réussi des références.
- [ ] **Connexion des résultats IA aux écrans Flutter :** activer le parcours caméra réel, afficher les réponses de FastAPI dans `results_screen.dart`, actualiser l'état d'enrôlement et gérer les erreurs.
- [ ] **Validation réelle de l'appel facial :** permettre au professeur de vérifier et corriger la liste complète des étudiants, puis appeler `POST /api/absences/valider` pour persister les résultats définitifs. Conserver l'appel manuel comme solution de secours.
- [ ] **Tests complets des deux parcours :** vérifier l'enrôlement (Flutter → FastAPI → IA → Firestore) et l'appel facial (Flutter → FastAPI → IA → comparaison → validation → Firestore), notamment les erreurs, les autorisations, la persistance et l'absence de conservation des données temporaires.
