# SmartAttendance — Guide d'intégration P1 → P2

## 1. Livraison P1

Branche : `feature/ia-video-detection` — commit `d2b25a1`.
[Dépôt GitHub](https://github.com/alhyanemohamed11/SmartAttendance/tree/feature/ia-video-detection).
P1 fournit OpenCV (extraction vidéo), MTCNN (détection) et le prétraitement facial. Validation locale rapportée : 38 tests P1 réussis, 259 tests backend réussis, 7 ignorés.

## 2. Tester P1 sans fusionner les branches

Depuis la racine du dépôt, dans PowerShell :

```powershell
git fetch origin
git worktree add --detach ..\SmartAttendance-P1-Test origin/feature/ia-video-detection
cd ..\SmartAttendance-P1-Test\backend
python -m pytest -v tests/test_p1_detection.py tests/test_p1_video.py
```

Utiliser un environnement virtuel IA avec les dépendances de `requirements-ai.txt`. Ce worktree ne modifie pas la branche personnelle P2. Pour intégrer temporairement P1 au code P2, convenir d'une branche de test commune avec l'équipe ; ne pas fusionner directement la branche officielle sans accord.

## 3. Interfaces fournies

```python
from app.ai.video import extraire_frames
from app.ai.detection import detecter, detecter_frame
```

| Fonction | Entrée | Sortie |
|---|---|---|
| `extraire_frames(video)` | MP4 sous forme de bytes | Itérateur de Frame |
| `detecter(contenu, photo_index)` | JPEG/PNG sous forme de bytes, index | Liste contenant exactement un Visage en cas de succès |
| `detecter_frame(frame)` | Frame | Liste de Visage, éventuellement vide |

`Frame` : `index`, `timestamp_ms`, `image` (NumPy BGR uint8).

`Visage` : `photo_index`, `visage_index`, `bbox` (x1,y1,x2,y2, bornes finales exclusives), `probabilite_detection`, `tenseur` (PyTorch CPU float32, 3×160×160, RGB, standardisé par MTCNN).

## 4. Démonstration FaceNet (prototype autonome)

Depuis `backend`, créer un script local de test non destiné au commit. Utiliser une photo consentie contenant un seul visage. Le modèle VGGFace2 doit être disponible dans le cache ou téléchargé lors du premier chargement.

```python
from pathlib import Path
import torch
import torch.nn.functional as F
from facenet_pytorch import InceptionResnetV1
from app.ai.detection import detecter

modele = InceptionResnetV1(pretrained='vggface2').eval().cpu()
photo = Path.home() / 'Downloads' / 'visage.jpg'
visage, = detecter(photo.read_bytes(), 0)
with torch.inference_mode():
    embedding = F.normalize(modele(visage.tenseur.unsqueeze(0)), p=2, dim=1)[0]
assert embedding.shape == (512,)
assert torch.isfinite(embedding).all()
print('Tenseur:', visage.tenseur.shape)
print('Embedding:', embedding.shape)
print('Norme:', embedding.norm().item())
```

Résultat attendu : tenseur (3,160,160), embedding (512,), norme proche de 1. Ce prototype illustre le contrat, ne remplace pas `embeddings.py` et ne constitue pas un test de reconnaissance d'identité.

## 5. Démonstration vidéo

```python
from pathlib import Path
from contextlib import closing
from app.ai.video import extraire_frames
from app.ai.detection import detecter_frame

video = (Path.home() / 'Downloads' / 'classe.mp4').read_bytes()
with closing(extraire_frames(video)) as frames:
    for frame in frames:
        visages = detecter_frame(frame)
        print(frame.index, frame.timestamp_ms, len(visages))
        # P2 : produire un embedding pour chaque visage retenu.
```

Profil A : MP4 720p maximum, 15 secondes, 30 MiB, 1 frame/seconde, maximum 15 frames ; seuil vidéo 20 px, enrôlement 40 px, confiance MTCNN 90 %. Une vidéo sans visage peut produire zéro détection sans erreur. Les détections cumulées ne représentent pas des identités uniques.

## 6. Responsabilités P2

- Implémenter `embeddings.py` avec FaceNet préentraîné VGGFace2, chargé une seule fois, mode eval et inference_mode.
- Produire des embeddings float32 de 512 dimensions, finis et normalisés L2 ; préserver les indices et l'ordre des observations.
- Ne pas appliquer une seconde standardisation aux pixels du tenseur MTCNN.
- Implémenter `enrolement.py` selon `CONTRAT_IA.md` : référence à partir de 1 à 5 photos, exactement un visage valide par photo ; coordonner la persistance Firestore avec P3.
- Respecter le consentement biométrique ; ne pas conserver les photos brutes ni publier les embeddings dans Git ou les logs.
- Ne pas confondre la probabilité MTCNN avec un score de reconnaissance d'identité.

## 7. Erreurs et validation

Enrôlement : `ApiError` HTTP 422 avec `aucun_visage`, `plusieurs_visages` ou `validation_echouee` selon le cas. Vidéo invalide : `video_invalide`. Ne pas transformer ces erreurs en enrôlement réussi.

Tests P2 conseillés : dimensions et type des embeddings, valeurs finies, norme L2, ordre des observations, erreurs d'enrôlement, cohérence entre photos consenties d'une même personne et personnes différentes, absence de persistance partielle en cas d'échec.

## 8. Limites

Les exemples ci-dessus n'ont pas été exécutés dans l'environnement de P2. Les tests P1 ne prouvent pas la précision FaceNet. Le profil A a été choisi après un benchmark CPU sur une vidéo ; la validation sur une classe réelle et les tests intégrés P1/P2/P3 restent nécessaires. Le contrat IA du dépôt reste la référence pour les signatures propres à P2 et les modalités de persistance.
