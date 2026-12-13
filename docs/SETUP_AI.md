# SmartAttendance — Préparation de l'environnement IA/ML

## 1. Objectif

Afin de faciliter le travail des quatre membres chargés de l'IA, Bilal Akensouss a préparé une structure commune de scripts Python et un fichier `backend/requirements-ai.txt` regroupant les dépendances nécessaires à la reconnaissance faciale et vocale.

Cette préparation constitue un point de départ : les fonctions contenant `NotImplementedError` restent à développer par leurs responsables. Les modèles ne sont pas stockés dans GitHub.

## 2. Répartition des responsabilités

| Personne | Script dans `backend/app/ia/` | Technologies et responsabilités |
|---|---|---|
| 1 | `face_detection.py` | OpenCV, MTCNN : détection, recadrage, alignement et qualité des visages |
| 2 | `face_embedding.py` | PyTorch, FaceNet InceptionResnetV1 : embeddings de 512 valeurs, enrôlement et stockage sécurisé |
| 3 | `face_recognition.py` | NumPy, SciPy, scikit-learn : distance euclidienne, association sans doublons, seuils, fusion multi-photos et tests |
| 4 | `voice_recognition.py` | SpeechBrain, ECAPA-TDNN, Silero VAD : embeddings vocaux, similarité cosinus, fusion visage/voix et intégration FastAPI |

## 3. Installation commune (Windows CMD)

Prérequis : Git, Python 3.11 ou 3.12 64 bits, connexion Internet pour la première installation. Python 3.11 est prévu par le cahier des charges ; Python 3.12 est utilisé dans l'environnement local de Bilal. La configuration proposée cible le CPU.

Depuis la racine du dépôt, après récupération de la branche contenant les fichiers :

```cmd
py -3.12 -m venv .venv
.venv\Scripts\activate.bat
python -m pip install --upgrade pip
python -m pip install -r backend\requirements-ai.txt
python -m pip check
```

Si vous utilisez Python 3.11, remplacez `-3.12` par `-3.11`. Sous Linux, utilisez `python3.11 -m venv .venv` puis `source .venv/bin/activate`.

Conserver les versions fixées dans le fichier, notamment NumPy 1.26.4, SciPy 1.13.1 et scikit-learn 1.5.2. NumPy 2.x est incompatible avec facenet-pytorch 2.6.0. Ne pas mettre à jour les dépendances individuellement sans vérifier leur compatibilité.

## 4. Télécharger et vérifier les modèles

Depuis la racine du dépôt, dans l'environnement activé, sous CMD :

```cmd
set TORCH_HOME=%USERPROFILE%\.cache\smartattendance\torch
set HF_HOME=%USERPROFILE%\.cache\smartattendance\huggingface
```

Redéfinir ces variables à chaque nouvelle session CMD. Sous Linux, utiliser `export` et des chemins adaptés. Si les modèles existent déjà dans un autre cache, utiliser ce cache pour éviter un nouveau téléchargement.

### P1 — MTCNN

Les poids de MTCNN sont inclus dans facenet-pytorch.

```cmd
python -c "from facenet_pytorch import MTCNN; MTCNN(keep_all=True, device='cpu'); print('MTCNN OK')"
```

### P2 — FaceNet

La première exécution télécharge les poids VGGFace2 dans le cache PyTorch.

```cmd
python -c "from facenet_pytorch import InceptionResnetV1; InceptionResnetV1(pretrained='vggface2').eval(); print('FaceNet OK')"
```

### P3 — Comparaison

Aucun modèle supplémentaire à télécharger.

```cmd
python -c "import numpy, scipy, sklearn; from scipy.optimize import linear_sum_assignment; print('Comparaison OK')"
```

### P4 — Voix

Télécharger ECAPA-TDNN depuis le dépôt officiel SpeechBrain sur Hugging Face. La stratégie COPY évite de dépendre des liens symboliques pour les fichiers locaux SpeechBrain sous Windows.

```cmd
python -c "from speechbrain.inference.speaker import EncoderClassifier; from speechbrain.utils.fetching import LocalStrategy; EncoderClassifier.from_hparams(source='speechbrain/spkrec-ecapa-voxceleb', savedir=r'%USERPROFILE%\.cache\smartattendance\ecapa', run_opts={'device':'cpu'}, local_strategy=LocalStrategy.COPY); print('ECAPA OK')"
python -c "from silero_vad import load_silero_vad; load_silero_vad(); print('Silero VAD OK')"
```

Les poids externes de FaceNet et ECAPA-TDNN ne sont pas téléchargés par la seule installation du fichier requirements. Il n'est pas nécessaire de télécharger les datasets complets VGGFace2 ou VoxCeleb ni d'entraîner les modèles depuis zéro.

## 5. Collaboration et intégration

- Chaque membre développe son script sur sa propre branche de travail et coordonne les interfaces avec les autres membres.
- P1 fournit les visages préparés à P2 ; P2 produit les embeddings ; P3 compare les embeddings aux références du groupe ; P4 traite la voix et intègre la fusion.
- Respecter les contrats API et Firestore communs. Harmoniser les dépendances avec celles du backend.
- Charger les modèles une seule fois au démarrage du serveur lors de l'intégration.
- Les résultats IA restent des propositions soumises à la validation du professeur. Préserver l'appel manuel et le consentement biométrique.
- Ne pas committer les environnements virtuels, caches, poids des modèles, secrets Firebase, photos, audios ou embeddings biométriques.

## 6. État de préparation

Les installations locales des parties 1 à 3 ont été déclarées réalisées par Bilal, mais la correction du conflit NumPy/SciPy reste à confirmer avec `pip check`. La partie 4 reste à installer et à tester. Les versions proposées pour la voix et leur compatibilité complète avec le backend ne sont pas encore validées. Les quatre scripts sont des squelettes, pas des modules fonctionnels.

Références internes : cahier des charges technique SmartAttendance et `REPARTITION_TACHES.md`.
