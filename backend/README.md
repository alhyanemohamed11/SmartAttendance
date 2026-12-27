
# SmartAttendance — Backend FastAPI

Backend de gestion des présences, des absences,
des utilisateurs et des traitements IA.

## 1. Technologies

- Python 3.11 ou 3.12.
- FastAPI.
- Uvicorn.
- Pydantic.
- Firebase Admin SDK.
- Cloud Firestore.
- OpenCV.
- MTCNN.
- FaceNet.
- PyTorch.
- SpeechBrain.

## 2. Installation

### Windows PowerShell

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements-dev.txt
```

### Windows CMD

```cmd
cd backend
python -m venv .venv
.venv\Scripts\activate.bat
python -m pip install -r requirements-dev.txt
```

### Linux

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements-dev.txt
```

### Dépendances IA

```bash
python -m pip install -r requirements-ai.txt
```

Les modèles IA utilisent initialement le CPU.

Le traitement vocal exige aussi `ffmpeg` installé au niveau du système
(`ffmpeg` doit être accessible dans le `PATH`; ce n'est pas un paquet Python).
Sur Debian ou Ubuntu :

```bash
sudo apt-get update
sudo apt-get install ffmpeg
ffmpeg -version
```

Le décodeur vérifie la présence de `ffmpeg` avant chaque traitement vocal.
En son absence, l'API répond `503 service_ia_indisponible` sans créer de
fichier audio temporaire.

Pour calibrer les seuils avec des volontaires ayant donné leur consentement,
placez leurs extraits (au moins deux par personne, deux personnes minimum)
dans un sous-répertoire pseudonymisé par volontaire, puis lancez depuis
`backend/` :

```bash
python -m scripts.calibrer_seuils_voix ./echantillons-consentis --consentement-confirme
```

Le script calcule les embeddings en mémoire, n'écrit aucun fichier et
n'affiche pas les identifiants ni les noms des fichiers audio. Les valeurs
proposées sont indicatives : validez-les sur d'autres volontaires et dans
les conditions réelles avant de les enregistrer dans les paramètres.

Réutiliser l'environnement virtuel existant si possible.

## 3. Configuration

Créer .env à partir de .env.example.

### Mode réel

```dotenv
AUTH_MODE=firebase
DATA_BACKEND=firestore
FIREBASE_CREDENTIALS=C:/chemin/firebase-adminsdk.json
```

Le fichier Firebase Admin doit rester en dehors de Git.

### Mode développement

```dotenv
AUTH_MODE=dev
DATA_BACKEND=memoire
```

Ce mode permet de tester le backend sans Firebase.

Les modes dev et memoire ne doivent pas être utilisés
en production.

### Mode émulateurs Firebase

Configurer les variables suivantes selon le guide Firebase :

```dotenv
AUTH_MODE=firebase
DATA_BACKEND=firestore
FIRESTORE_EMULATOR_HOST=127.0.0.1:8085
FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099
```

Consulter docs/SETUP_FIREBASE.md.

## 4. Lancement

Depuis backend/, environnement virtuel activé :

```bash
python -m uvicorn app.main:create_app --factory --host 0.0.0.0 --port 8000 --reload
```

URLs disponibles :

- http://localhost:8000/health
- http://localhost:8000/docs
- http://localhost:8000/openapi.json

Le paramètre --host 0.0.0.0 permet au téléphone
d'accéder au serveur sur le réseau local.

## 5. Authentification

Flutter authentifie l'utilisateur avec Firebase Authentication.

Le client transmet le jeton Firebase :

```http
Authorization: Bearer FIREBASE_ID_TOKEN
```

FastAPI :

1. Vérifie le jeton avec Firebase Admin SDK.
2. Récupère l'identifiant Firebase.
3. Charge le profil utilisateurs/{uid}.
4. Vérifie que le compte est actif.
5. Vérifie le rôle et les autorisations.

Rôles :

- admin
- professeur
- etudiant

## 6. Services métier

Les services métier assurent :

- Gestion des utilisateurs.
- Gestion du référentiel.
- Gestion des affectations.
- Gestion des séances.
- Appel manuel.
- Sauvegarde des brouillons.
- Validation définitive.
- Gestion des absences.
- Réclamations.
- Notifications.
- Tableau de bord.
- Paramètres.
- Journalisation.

Les signatures sont définies dans :

app/services/interfaces.py

Les implémentations métier se trouvent dans :

app/services/metier/

## 7. Accès aux données

Les services accèdent aux données à travers un dépôt.

| Dépôt | Utilisation |
|---|---|
| MemoireDepot | Développement et tests |
| FirestoreDepot | Mode réel |

Les dépôts sont définis dans :

app/repositories/depot.py

Les écritures groupées doivent être atomiques.

Les identifiants déterministes évitent les doublons :

- absences/{seance_id}__{etudiant_id}
- reclamations/{absence_id}
- affectations/{professeur_id}__{module_id}__{groupe_id}

## 8. Initialisation des données

```bash
python -m scripts.seed --mot-de-passe "MOT_DE_PASSE_TEST"
```

Chaque utilisateur Firebase Authentication doit posséder
un profil correspondant dans Firestore.

Ne pas créer uniquement un compte Authentication
sans créer son profil.

## 9. Structure du backend

```text
backend/
  app/
    main.py
    config.py
    errors.py
    deps.py
    firebase.py

    auth/
      tokens.py

    repositories/
      depot.py
      comptes.py
      profils.py
      demo.py

    schemas/

    routers/
      ia.py

    services/
      interfaces.py
      registre.py
      metier/

    ia/
      __init__.py
      types.py
      video.py
      detection.py
      embeddings.py
      enrolement.py
      reconnaissance.py
      service.py
      voix.py
      fusion.py

  scripts/
    seed.py

  tests/

  requirements.txt
  requirements-dev.txt
  requirements-ai.txt
  .env.example
  README.md
```

Le dossier app/ia/ représente la structure cible
des modules IA à préparer et à implémenter.

## 10. Endpoints IA

| Méthode | Endpoint | Entrée |
|---|---|---|
| POST | /api/enrolement/visage | Photos |
| POST | /api/enrolement/voix | Audios |
| POST | /api/reconnaissance | Vidéo |
| POST | /api/reconnaissance/voix | Audios |
| POST | /api/reconnaissance/combinee | Vidéo et audios |

Les fichiers sont transmis en multipart/form-data.

### Enrôlement facial

Champs :

- etudiant_id
- consentement
- photos

Une à cinq photos JPEG ou PNG.

Chaque photo doit contenir exactement un visage.

### Reconnaissance faciale

Champs :

- seance_id
- video

Le professeur doit être propriétaire de la séance.

### Reconnaissance combinée

Champs :

- seance_id
- video
- audios

Les enregistrements vocaux sont transmis séparément
de la vidéo.

## 11. Modules IA

### types.py

Structures de données communes aux modules.

### video.py

- Vérification du contenu vidéo.
- Lecture avec OpenCV.
- Extraction des frames.
- Gestion des fichiers temporaires.

### detection.py

- Détection avec MTCNN.
- Localisation des visages.
- Recadrage et alignement.
- Vérification de la qualité.
- Prétraitement pour FaceNet.

### embeddings.py

- Chargement du modèle InceptionResnetV1.
- Génération des embeddings de 512 dimensions.
- Normalisation des embeddings.
- Calcul des références biométriques.

### enrolement.py

- Vérification du consentement.
- Traitement des photos individuelles.
- Génération de l'embedding de référence.
- Enregistrement sécurisé dans Firestore.
- Mise à jour du statut d'enrôlement.

### reconnaissance.py

- Chargement des références du groupe.
- Comparaison avec la distance euclidienne.
- Application des seuils.
- Fusion des observations multi-frames.
- Suppression des doublons.
- Génération des propositions.

### service.py

- Orchestration des modules IA.
- Intégration avec FastAPI.
- Gestion des erreurs.
- Construction des réponses.

### voix.py

- Prétraitement audio.
- Extraction des embeddings vocaux.
- Reconnaissance du locuteur.
- Similarité cosinus.

### fusion.py

- Combinaison des résultats faciaux et vocaux.

## 12. Traitement vidéo

Contraintes :

- Format MP4.
- Une vidéo par requête.
- Taille maximale : 30 Mo.
- Durée maximale : 15 secondes.
- Résolution cible : 720p.
- Une frame extraite par seconde.
- Maximum de 15 frames.

Pipeline :

```text
FastAPI
   |
Validation du média
   |
OpenCV VideoCapture
   |
Extraction des frames
   |
MTCNN
   |
FaceNet
   |
Comparaison
   |
Fusion multi-frames
   |
ReconnaissanceOut
```

Les frames sont traitées côté serveur.

Les fichiers temporaires sont supprimés après traitement,
y compris lorsqu'une erreur survient.

Les vidéos et les frames ne sont pas enregistrées
dans Firestore.

Les traitements CPU lourds ne doivent pas bloquer
la boucle événementielle de FastAPI.

## 13. Embeddings faciaux

Le modèle FaceNet génère des vecteurs de 512 dimensions.

Les embeddings de référence sont enregistrés
dans les documents étudiants de Firestore.

Les embeddings ne doivent jamais être transmis au mobile.

La distance euclidienne permet de comparer
les embeddings observés aux références.

Seuils initiaux :

- Distance <= 0.90 : present.
- Distance > 0.90 et <= 1.10 : a_verifier.
- Distance > 1.10 : non_reconnu.

Ces seuils doivent être calibrés avec des tests réels.

## 14. Résultats IA

Le moteur retourne une proposition par étudiant du groupe.

Statuts :

- present
- a_verifier
- non_reconnu

Un étudiant visible dans plusieurs frames ne doit
être comptabilisé qu'une seule fois.

L'IA ne valide jamais une absence.

## 15. Validation définitive

Endpoint :

POST /api/absences/valider

La validation doit :

- Vérifier le propriétaire de la séance.
- Vérifier que la séance n'est pas déjà validée.
- Vérifier que tous les étudiants du groupe sont présents
  dans la liste de validation.
- Accepter uniquement present et absent.
- Créer les absences.
- Clôturer la séance.
- Créer les notifications.
- Journaliser l'opération.

Les opérations doivent être atomiques.

## 16. Règles métier

- Un professeur accède uniquement à ses séances.
- Un étudiant accède uniquement à ses propres données.
- Une affectation valide est obligatoire pour créer une séance.
- Les conflits horaires sont refusés.
- Une séance validée ne peut plus être modifiée.
- Une seule réclamation est autorisée par absence.
- Les emails et matricules doivent être uniques.
- La suppression d'un compte correspond à sa désactivation.
- Les actions sensibles sont journalisées.
- Les brouillons d'appel sont fusionnés sans effacer
  les informations non concernées.

## 17. Gestion des erreurs

Format uniforme :

```json
{
  "code": "service_ia_indisponible",
  "message": "Utilisez l'appel manuel."
}
```

| HTTP | Signification |
|---|---|
| 400 | Requête invalide |
| 401 | Authentification invalide |
| 403 | Accès refusé |
| 404 | Ressource introuvable |
| 409 | Conflit métier |
| 413 | Fichier trop volumineux |
| 415 | Type de média invalide |
| 422 | Validation échouée |
| 500 | Erreur interne |
| 503 | Service IA indisponible |

Une vidéo corrompue ou trop longue doit produire
une erreur 422 video_invalide.

Tant que le moteur IA réel n'est pas intégré,
le service IA retourne une erreur 503.

L'appel manuel reste disponible.

## 18. Sécurité

- Authentification Firebase obligatoire en mode réel.
- Contrôle des rôles.
- Vérification des droits sur les séances.
- Validation du contenu des médias.
- Limitation des tailles et durées.
- Protection des embeddings.
- Consentement biométrique.
- Suppression des médias temporaires.
- Utilisation de HTTPS pour les données réelles.
- Aucune clé Firebase Admin dans Git.

## 19. Tests

```bash
python -m pytest
```

Tests existants à conserver :

- tests/test_contrat.py
- tests/test_metier.py
- tests/test_emulateurs.py
- tests/test_firestore_depot.py

Les tests du contrat vérifient notamment les routes
et les autorisations définies dans CONTRAT_API.md.

Tests IA à préparer :

- Validation des fichiers vidéo.
- Extraction des frames.
- Détection faciale.
- Génération des embeddings.
- Enrôlement.
- Comparaison.
- Fusion multi-frames.
- Gestion des doublons.
- Gestion des erreurs.
- Validation finale.

Les tests utilisant les émulateurs Firebase nécessitent
leur démarrage préalable.

## 20. Limites connues

- Les algorithmes IA restent à implémenter et à tester.
- La compatibilité des codecs vidéo doit être vérifiée.
- Les performances CPU doivent être mesurées.
- Les seuils doivent être calibrés.
- Les délais de traitement doivent être adaptés aux mesures.
- Le dépôt Firestore ne possède pas de verrou global
  entre plusieurs instances du serveur.

## 21. Documentation

- ../CONTRAT_API.md
- ../CONTRAT_FIRESTORE.md
- ../CONTRAT_IA.md
- ../REPARTITION_TACHES_IA.md
- ../docs/SETUP_FIREBASE.md
- ../docs/TESTS_MANUELS.md
