# SmartAttendance — Contrat technique IA

**Version 2.2 — Séparation des services facial et vocal**

Branche de préparation : `feature/ia-video-preparation` — cible : `feature/ia-integration`

Ce document définit les interfaces communes entre les quatre membres responsables de l'intelligence artificielle.

Les modifications du contrat API liées à la vidéo doivent être validées collectivement avant implémentation.

## 1. Objectif

SmartAttendance utilise une courte vidéo de la salle pour proposer les présences des étudiants.

Le serveur extrait des images de la vidéo et applique le pipeline de reconnaissance faciale existant.

L'enrôlement individuel des étudiants reste basé sur des photos.

Aucun entraînement de modèle depuis zéro n'est prévu.

## 2. Architecture générale

### Enrôlement facial

Flutter
→ Photos individuelles
→ FastAPI
→ OpenCV / MTCNN
→ FaceNet / PyTorch
→ Embedding de référence
→ Firebase Cloud Firestore.

### Appel facial

Flutter
→ Vidéo de la salle
→ FastAPI
→ OpenCV VideoCapture
→ Extraction des frames
→ MTCNN
→ FaceNet / PyTorch
→ Embeddings temporaires
→ Comparaison
→ Fusion des résultats
→ Validation du professeur
→ Firestore.

## 3. Organisation des modules

Structure cible (squelettes fournis, intégration à vérifier) :

    backend/
    ├── app/
    │   ├── ai/
    │   │   ├── __init__.py
    │   │   ├── types.py
    │   │   ├── video.py
    │   │   ├── detection.py
    │   │   ├── embeddings.py
    │   │   ├── enrolement.py
    │   │   ├── reconnaissance.py
    │   │   ├── service_visage.py
    │   │   ├── service_voix.py
    │   │   ├── service.py
    │   │   ├── voix.py
    │   │   └── fusion.py
    │   ├── routers/
    │   │   └── ia.py
    │   ├── schemas/
    │   │   └── ia.py
    │   └── services/
    │       ├── interfaces.py
    │       └── registre.py
    ├── tests/
    ├── requirements.txt
    └── requirements-ai.txt

### Responsabilités

| Fichier | Responsable |
|---|---|
| types.py | Interface commune |
| video.py | Personne 1 |
| detection.py | Personne 1 |
| embeddings.py | Personne 2 |
| enrolement.py | Personne 2 |
| reconnaissance.py | Personne 3 |
| service_visage.py | Personne 3 (enrôlement avec Personne 2) |
| service_voix.py | Personne 4 |
| service.py | Commun : délégation et raccordement |
| voix.py | Personne 4 |
| fusion.py | Personnes 3 et 4, ultérieurement |
| Intégration Flutter de l’enrôlement facial | Personne 3, en coordination avec Personne 2 |

Les noms et signatures des interfaces communes doivent être validés avant le développement parallèle.

## 4. Environnement technique

- Python 3.11 ou 3.12.
- OpenCV 4.11.0.86.
- facenet-pytorch 2.6.0.
- PyTorch 2.2.2 CPU.
- torchvision 0.17.2 CPU.
- NumPy 1.26.4.
- SciPy 1.13.1.
- FaceNet InceptionResnetV1 pré-entraîné sur VGGFace2.
- Firebase Admin SDK.
- FastAPI.

Les versions détaillées sont définies dans `backend/requirements-ai.txt`.

Les modèles doivent être chargés une seule fois par processus.

Utiliser le mode eval() et l'inférence sans gradients.

Ne pas télécharger les modèles à chaque requête.

Limiter la concurrence et exécuter les traitements synchrones lourds dans des threads de travail bornés.

Le backend et l'appel manuel doivent rester utilisables si les modèles IA sont indisponibles.

## 5. Personne 1 — Traitement vidéo

### 5.1 Paramètres proposés

| Paramètre | Valeur |
|---|---|
| Format | MP4 |
| Durée maximale | 15 secondes |
| Résolution de capture | 1280 × 720 |
| Taille maximale | 30 Mio |
| Intervalle d'extraction | 1 seconde |
| Nombre maximal de frames | 15 |
| Audio | Désactivé |

Ces paramètres sont configurables et doivent être validés par des tests de performance.

### 5.2 Extraction des frames

Le module `video.py` doit :

- Vérifier le contenu réel de la vidéo.
- Refuser les vidéos vides, invalides ou trop volumineuses.
- Vérifier la durée et les dimensions décodées.
- Lire la vidéo avec OpenCV VideoCapture.
- Extraire les frames selon l'intervalle configuré.
- Limiter le nombre de frames et le temps de décodage.
- Éviter de charger toutes les frames en mémoire.
- Libérer VideoCapture après traitement.
- Supprimer les fichiers temporaires, même en cas d'erreur.

Interface proposée :

```python
@dataclass(frozen=True)
class Frame:
    index: int
    timestamp_ms: float
    image: np.ndarray

def extraire_frames(
    video: bytes,
    intervalle_secondes: float = 1.0,
    max_frames: int = 15,
) -> Iterator[Frame]:
    ...
```

Les frames sont retournées au format OpenCV BGR.

Si OpenCV nécessite un chemin de fichier, utiliser un fichier temporaire sécurisé, fermé avant ouverture par VideoCapture et supprimé dans un bloc finally.

Ne jamais utiliser directement le nom de fichier fourni par le client comme chemin local.

## 6. Personne 1 — Détection des visages

Le module `detection.py` utilise MTCNN.

Interface commune :

```python
@dataclass(frozen=True)
class Visage:
    photo_index: int
    visage_index: int
    bbox: tuple[int, int, int, int]
    probabilite_detection: float
    tenseur: torch.Tensor

def detecter(
    contenu: bytes,
    photo_index: int,
) -> list[Visage]:
    ...

def detecter_frame(
    frame: Frame,
) -> list[Visage]:
    ...
```

Le champ `photo_index` est conservé pour assurer la compatibilité avec les modules suivants.

Dans le parcours vidéo, il représente l'index de la frame.

### Prétraitement

- Convertir BGR vers RGB pour les frames vidéo.
- Corriger l'orientation des photos d'enrôlement.
- Respecter l'orientation de la vidéo.
- Détecter les visages avec MTCNN.
- Recadrer les visages.
- Vérifier leur taille et leur qualité.
- Écarter les visages inutilisables pendant l'appel.

Configuration MTCNN :

- keep_all=True
- image_size=160
- post_process=True

Format de sortie :

- torch.Tensor
- float32
- CPU
- Shape : (3, 160, 160)
- Standardisation : (pixel - 127.5) / 128

La standardisation ne doit être appliquée qu'une seule fois.

Le recadrage MTCNN ne garantit pas à lui seul un alignement géométrique par landmarks.

La probabilité de détection n'est pas une probabilité d'identité.

La bounding box utilise le format (x1, y1, x2, y2), en pixels, avec x2 et y2 exclusifs.

### Cas particuliers

Enrôlement :

- Aucun visage : erreur 422 aucun_visage.
- Plusieurs visages : erreur 422 plusieurs_visages.
- Visage de qualité insuffisante : erreur 422 validation_echouee.

Appel facial :

- Plusieurs visages autorisés par frame.
- Une frame sans visage retourne une liste vide.
- Une vidéo valide sans visage ne produit aucune présence proposée.
- Une vidéo invalide produit une erreur explicite.

## 7. Personne 2 — Extraction des embeddings

Le module `embeddings.py` reçoit les visages préparés par la personne 1.

```python
@dataclass(frozen=True)
class Observation:
    photo_index: int
    visage_index: int
    embedding: np.ndarray

def extraire(
    visages: list[Visage],
) -> list[Observation]:
    ...

def reference(
    observations: list[Observation],
) -> np.ndarray:
    ...
```

Modèle :

    InceptionResnetV1(pretrained="vggface2")

Caractéristiques :

- Embedding de 512 dimensions.
- Type NumPy float32.
- Shape : (512,).
- Valeurs finies.
- Normalisation L2.
- Norme égale à 1 avec une tolérance de 1e-4.

Conserver les index des visages et des frames.

Retourner une observation par visage dans le même ordre.

Une liste vide retourne une liste vide.

Rejeter les embeddings invalides, nuls, NaN ou Inf.

Ne pas appliquer une deuxième normalisation des pixels.

Utiliser les mêmes poids et le même prétraitement pour l'enrôlement et l'appel facial.

## 8. Personne 2 — Enrôlement facial

L'administrateur crée d'abord le compte étudiant.

Il capture ensuite entre une et cinq photos individuelles après vérification du consentement.

Le backend vérifie :

- L'existence de l'étudiant.
- Son rôle.
- L'activité du compte.
- L'autorisation de l'administrateur.
- Le consentement biométrique.

Chaque photo doit contenir exactement un visage exploitable.

Générer les embeddings puis calculer leur moyenne normalisée L2.

Vérifier la cohérence des photos et de l'identité déclarée.

Le contrat Firestore conserve un seul embedding facial de 512 valeurs par étudiant.

### Stockage Firestore

Collection : `etudiants`

Document : `etudiants/{uid}`

| Champ | Valeur |
|---|---|
| embedding_visage | Tableau de 512 valeurs |
| consentement_biometrique | true |
| consentement_le | Timestamp UTC |
| enrole_visage | true après succès |
| enrole_visage_le | Timestamp UTC |

Sérialisation :

    embedding.astype(float).tolist()

Vérifier de nouveau le consentement et l'activité du compte avant l'écriture définitive.

Utiliser une transaction ou des préconditions adaptées aux modifications concurrentes.

Mettre à jour atomiquement l'embedding, le statut et le journal d'enrôlement.

Ne jamais remplacer une référence valide par une référence invalide.

Prévoir le ré-enrôlement et la révocation des données biométriques.

Les photos individuelles ne sont pas conservées.

Les embeddings temporaires de l'appel ne sont pas enregistrés.

### Réponse API

```json
{
  "etudiant_id": "uid123",
  "modalite": "visage",
  "enrole": true,
  "nb_echantillons": 3,
  "qualite": null
}
```

Retourner un succès uniquement après l'enregistrement réel dans Firestore.

## 9. Personne 3 — Reconnaissance faciale

Le module `reconnaissance.py` reçoit :

- Les embeddings temporaires des visages détectés.
- Les embeddings de référence du groupe.
- La liste complète des étudiants actifs.
- Les seuils de reconnaissance.

```python
@dataclass(frozen=True)
class Proposition:
    etudiant_id: str
    statut: StatutIA
    score: float | None = None

def comparer(
    observations: list[Observation],
    etudiants_ids: list[str],
    references: dict[str, np.ndarray],
    seuil_bas: float = 0.90,
    seuil_haut: float = 1.10,
) -> list[Proposition]:
    ...
```

### Comparaison

Utiliser la distance euclidienne entre embeddings normalisés.

Valeurs indicatives :

- seuil_bas = 0.90
- seuil_haut = 1.10

ServiceVisage (personne 3) lit les seuils depuis les paramètres métier existants et les transmet à comparer(). Le module reconnaissance.py reste indépendant de Firestore. Vérifier 0,5 ≤ seuil bas < seuil haut ≤ 1,5. Les valeurs par défaut servent aux tests ; une configuration invalide doit être signalée.

Ces valeurs doivent être calibrées expérimentalement.

| Distance | Statut |
|---|---|
| d <= seuil_bas | present |
| seuil_bas < d <= seuil_haut | a_verifier |
| d > seuil_haut | non_reconnu |

### Association et fusion

- Comparer uniquement avec les étudiants du groupe concerné.
- Utiliser uniquement les références valides et consenties.
- Un visage correspond au maximum à un étudiant.
- Un étudiant ne peut être identifié qu'une seule fois dans une frame.
- Utiliser une association bipartite avec possibilité de non-affectation.
- Ne pas forcer une correspondance.
- Fusionner les résultats des différentes frames par UID.
- Conserver le meilleur score admissible.
- Traiter les identités ambiguës comme des cas à vérifier.
- Ne jamais compter plusieurs fois le même étudiant.
- Retourner une entrée par étudiant actif du groupe.
- Inclure les étudiants non enrôlés avec le statut non_reconnu.
- Ne pas créer de faux identifiants pour les visages inconnus.
- Ne jamais déclarer automatiquement un étudiant absent.

La reconnaissance ne modifie ni les absences ni le statut de validation de la séance.

## 10. Personne 3 — Intégration faciale FastAPI et Flutter

Le module `service_visage.py` contient ServiceVisage et orchestre les modules faciaux. La personne 4 ne développe pas cette partie.

### Enrôlement (avec la personne 2)

1. Vérifier les autorisations.
2. Vérifier le consentement.
3. Appeler le module de détection.
4. Appeler le module d'extraction des embeddings.
5. Enregistrer la référence dans Firestore.
6. Retourner le résultat d'enrôlement.

### Finalisation de l'enrôlement facial dans Flutter

Responsable : personne 3, en coordination avec la personne 2.

- Réutiliser la capture, la compression et l’envoi multipart des photos existants.
- Exploiter la réponse réelle de `POST /api/enrolement/visage` et vérifier l’identifiant étudiant et le statut `enrole`.
- Actualiser le statut dans Flutter uniquement après succès réel de la persistance Firestore.
- Afficher les erreurs du backend, permettre une nouvelle tentative et vérifier le nettoyage des photos temporaires.
- Tester le parcours complet Flutter → FastAPI → IA → Firestore → Flutter.

Fichiers concernés : `mobile/lib/core/camera/f9_capture_screen.dart`, `mobile/lib/core/camera/f9_camera.dart` et `mobile/lib/features/admin/presentation/enrolement_screen.dart`.

La personne 2 reste responsable de la référence et de sa persistance ; la personne 1 reste responsable de la détection.

### Appel facial

1. Vérifier le professeur et la séance.
2. Vérifier que la séance n'est pas déjà validée.
3. Charger les étudiants actifs du groupe.
4. Charger les embeddings de référence autorisés.
5. Lire les seuils faciaux enregistrés puis appeler le module d'extraction des frames.
6. Détecter les visages dans les frames.
7. Extraire les embeddings temporaires.
8. Comparer et fusionner les résultats.
9. Retourner les propositions.
10. Libérer les ressources et supprimer les médias temporaires.

### Intégration existante

Réutiliser :

- `backend/app/services/interfaces.py`
- `backend/app/services/registre.py`
- `backend/app/routers/ia.py`
- `backend/app/schemas/ia.py`
- `backend/app/repositories/depot.py`
- `backend/app/main.py`

Le fichier `service.py` contient ServiceIA, façade commune qui délègue à ServiceVisage et ServiceVoix. Le raccordement de cette façade dans main.py et registre.py est collectif. Remplacer progressivement `IAIndisponible` par le service opérationnel, sans rendre le facial dépendant de la disponibilité du vocal ni inversement. Chaque service conserve son erreur 503 tant qu’il est indisponible.

Les fonctionnalités IA non implémentées doivent continuer à retourner HTTP 503.

Ne jamais retourner de résultats fictifs comme résultats réels.

Respecter la configuration IA_FORCE_UNAVAILABLE.

## 11. Contrat API

Toutes les routes utilisent multipart/form-data et un Firebase ID token Bearer.

### Enrôlement facial

    POST /api/enrolement/visage

Champs :

| Champ | Type |
|---|---|
| etudiant_id | string |
| consentement | true |
| photos | 1 à 5 fichiers JPEG/PNG |

Taille maximale : 8 Mio par photo.

### Appel facial

    POST /api/reconnaissance

Champs :

| Champ | Type |
|---|---|
| seance_id | string |
| video | fichier MP4 unique |

Type MIME attendu : video/mp4.

Taille maximale proposée : 30 Mio.

Le champ photos est remplacé par video pour cette route.

### Réponse de reconnaissance

```json
{
  "seance_id": "s2",
  "mode": "visage",
  "metrique": "distance_euclidienne",
  "seuils": {
    "bas": 0.9,
    "haut": 1.1
  },
  "nb_photos": 10,
  "nb_visages_detectes": 25,
  "resultats": [
    {
      "etudiant_id": "uid123",
      "statut": "present",
      "score": 0.52
    },
    {
      "etudiant_id": "uid456",
      "statut": "non_reconnu",
      "score": null
    }
  ]
}
```

Pour conserver la compatibilité du schéma existant, nb_photos représente le nombre de frames analysées dans le parcours vidéo.

Un renommage vers nb_frames pourra être réalisé ultérieurement après validation collective.

nb_visages_detectes représente le nombre total de détections dans les frames, et non le nombre d'étudiants uniques.

### Reconnaissance vocale

    POST /api/enrolement/voix
    POST /api/reconnaissance/voix

Les contrats vocaux existants restent inchangés.

### Mode combiné

    POST /api/reconnaissance/combinee

Champs proposés :

- seance_id
- video : un fichier MP4
- audios : fichiers audio selon le contrat existant

Le mode combiné sera implémenté après stabilisation du facial et du vocal.

## 12. Interfaces du service IA

Le type Fichier existant est conservé :

```python
Fichier(
    nom: str,
    type_mime: str,
    contenu: bytes,
)
```

Signatures cibles :

```python
def enroler_visage(
    self,
    demandeur: Profil,
    etudiant_id: str,
    photos: list[Fichier],
) -> EnrolementOut:
    ...

def reconnaitre(
    self,
    demandeur: Profil,
    seance_id: str,
    video: Fichier,
) -> ReconnaissanceOut:
    ...

def enroler_voix(
    self,
    demandeur: Profil,
    etudiant_id: str,
    audios: list[Fichier],
) -> EnrolementOut:
    ...

def reconnaitre_voix(
    self,
    demandeur: Profil,
    seance_id: str,
    audios: list[Fichier],
) -> ReconnaissanceOut:
    ...

def reconnaitre_combinee(
    self,
    demandeur: Profil,
    seance_id: str,
    video: Fichier,
    audios: list[Fichier],
) -> ReconnaissanceOut:
    ...
```

Les signatures de reconnaitre et reconnaitre_combinee utilisent une vidéo. Le stub IAIndisponible accepte déjà les arguments variables et ne nécessite pas de modification. Les routeurs et tests doivent respecter le nouveau contrat.

## 13. Gestion des erreurs

Format :

```json
{
  "code": "validation_echouee",
  "message": "La vidéo est invalide."
}
```

| HTTP | Code | Situation |
|---|---|---|
| 401 | Selon contrat auth | Jeton invalide |
| 403 | acces_refuse | Accès interdit |
| 404 | introuvable | Ressource inexistante |
| 409 | seance_deja_validee | Séance clôturée |
| 413 | fichier_trop_volumineux | Taille excessive |
| 415 | type_media_invalide | Format interdit |
| 422 | validation_echouee | Média invalide |
| 422 | video_invalide | Vidéo vide, corrompue ou non conforme |
| 422 | consentement_requis | Consentement absent |
| 422 | aucun_visage | Enrôlement invalide |
| 422 | plusieurs_visages | Enrôlement invalide |
| 503 | service_ia_indisponible | IA indisponible |

Ne pas exposer les traces Python, les embeddings, les fichiers ou les secrets.

Fermer les UploadFile même en cas d'erreur.

Limiter la taille totale des requêtes et les ressources utilisées par le décodage.

## 14. Application Flutter

Le mode réel est activé par défaut.

    flutter run

Le mode simulation reste réservé aux tests explicites :

    flutter run --dart-define=USE_MOCK=true

### Appel facial

- Sélectionner une séance.
- Ouvrir la caméra.
- Enregistrer une courte vidéo sans audio.
- Afficher la durée de l'enregistrement.
- Arrêter automatiquement à la durée maximale.
- Permettre de recommencer ou d'annuler.
- Envoyer la vidéo à FastAPI via Dio.
- Afficher l'état du traitement.
- Afficher les propositions reçues du serveur.
- Supprimer la vidéo locale après utilisation.
- Proposer l'appel manuel en cas d'erreur.

### Enrôlement

Conserver la capture des photos individuelles.

Actualiser le statut d'enrôlement uniquement après succès réel de FastAPI. Ce raccordement Flutter relève de la personne 3, en coordination avec la personne 2.

### Délais

- Connexion : 15 secondes.
- Requêtes classiques : 15 secondes.
- Requêtes IA classiques : 30 secondes.
- Envoi vidéo : délai proposé de 120 secondes, à vérifier sur CPU.

Mesurer le traitement vidéo sur CPU avant de fixer un nouveau délai IA.

## 15. Validation finale

Charger la liste complète des étudiants :

    GET /api/seances/{id}/appel

Associer les résultats IA par identifiant étudiant.

Permettre au professeur de vérifier et corriger chaque proposition.

Ne pas convertir automatiquement non_reconnu ou a_verifier en absent.

Enregistrement du brouillon :

    PUT /api/seances/{id}/appel

Validation définitive :

    POST /api/absences/valider

Exemple :

```json
{
  "seance_id": "s2",
  "mode": "visage",
  "statuts": [
    {
      "etudiant_id": "uid123",
      "statut": "present",
      "score": 0.52
    },
    {
      "etudiant_id": "uid456",
      "statut": "absent",
      "score": null
    }
  ]
}
```

Les statuts définitifs sont present ou absent après décision explicite du professeur.

Ne pas inventer de score pour une décision manuelle.

Réutiliser le service métier existant pour enregistrer les absences, clôturer la séance et notifier les étudiants.

## 16. Reconnaissance vocale

Responsable : personne 4 exclusivement pour le vocal. `voix.py` réalise le traitement audio et la comparaison ; `service_voix.py` orchestre l’enrôlement et la reconnaissance vocale dans FastAPI. Le service vérifie les droits, le consentement, la séance, charge les références et les seuils vocaux, persiste les références valides et retourne les réponses API. Il ne dépend pas du moteur facial. Le développement vocal peut commencer en parallèle.

- SpeechBrain ECAPA-TDNN.
- Modèle speechbrain/spkrec-ecapa-voxceleb.
- Audio mono 16 kHz.
- Détection de parole avec Silero VAD.
- Embedding vocal de 192 dimensions.
- Normalisation L2.
- Comparaison par similarité cosinus.
- Consentement obligatoire.
- Aucun stockage des enregistrements audio bruts.

Collection : empreintes_voix.

Champs existants :

- etudiant_id
- embedding
- modele
- nb_echantillons
- cree_le
- maj_le

Seuils indicatifs :

- voix_seuil_present : 0.75
- voix_seuil_verifier : 0.55

Les seuils doivent être calibrés.

## 17. Mode combiné

Responsabilité collective des personnes 3 et 4 après validation des deux services indépendants. `fusion.py` traite les propositions ; `service.py` orchestre le mode combiné. Cette tâche ne relève pas de la personne 4 seule.

Fusionner les résultats faciaux et vocaux.

Poids indicatifs :

- Visage : 0.6.
- Voix : 0.4.

Ne pas moyenner directement une distance euclidienne et une similarité cosinus.

Convertir les scores vers une échelle commune calibrée.

En cas de contradiction ou de modalité manquante, demander une vérification humaine.

Le mode combiné reste indisponible jusqu'à validation des règles de fusion.

## 18. Sécurité et confidentialité

- Utiliser HTTPS pour les échanges réels.
- Vérifier les rôles et les autorisations côté backend.
- Vérifier le consentement des personnes filmées.
- Prévoir une alternative manuelle.
- Ne pas conserver les vidéos, frames ou photos brutes.
- Ne pas conserver les embeddings temporaires.
- Protéger les embeddings de référence.
- Ne jamais retourner les embeddings au mobile.
- Ne pas enregistrer de biométrie dans les logs.
- Supprimer les fichiers temporaires en cas de succès, erreur ou annulation.
- Ne pas pousser les données biométriques sur GitHub.
- Ne pas pousser les poids volumineux, caches ou environnements virtuels.
- Prévoir la révocation et la suppression des références biométriques.
- Limiter les accès Firebase Admin SDK.
- Vérifier les obligations légales applicables avant utilisation réelle.

La reconnaissance faciale ne constitue pas une preuve absolue d'identité.

Le pipeline de base ne garantit pas la détection de vivacité.

## 19. Tests

### Personne 1

- Vidéo MP4 valide.
- Vidéo vide ou corrompue.
- Vidéo trop longue ou volumineuse.
- Extraction des frames.
- Respect du nombre maximal de frames.
- Conversion BGR vers RGB.
- Détection de plusieurs visages.
- Aucun visage.
- Visage flou.
- Photos d'enrôlement.
- Suppression des fichiers temporaires.

### Personne 2

- Embedding de 512 dimensions.
- Normalisation L2.
- Reproductibilité du prétraitement.
- Agrégation des références.
- Enrôlement sans consentement.
- Enrôlement invalide sans écriture partielle.
- Enregistrement réel dans Firestore.

### Personne 3

- Distance euclidienne.
- Bornes des seuils.
- Visages inconnus.
- Références invalides.
- Doublons dans une frame.
- Doublons entre plusieurs frames.
- Identités ambiguës.
- Faux positifs et faux négatifs.

### Personne 3 — Tests d’intégration faciale supplémentaires

- Intégration des modules faciaux et lecture des seuils.
- Autorisations FastAPI, séance d’un autre professeur ou déjà validée.
- Service facial indisponible et réponses conformes aux schémas.
- Enrôlement Flutter : confirmation après persistance, actualisation du statut, erreurs et nouvelle tentative.

### Personne 4

- Prétraitement audio, VAD, embeddings 192D et similarité cosinus.
- Enrôlement vocal, consentement et persistance.
- Autorisations, séance d’un autre professeur ou déjà validée.
- Service vocal indisponible, réponses conformes et nettoyage audio.

### Tests collectifs des services

- Délégation de ServiceIA aux deux services.
- Indépendance des modalités et comportement 503.
- Fusion après stabilisation des deux pipelines.

### Tests d'intégration

- Flutter → Vidéo → FastAPI → IA → Propositions.
- Enrôlement → Firestore → Actualisation Flutter.
- Validation → Firestore → Historique étudiant.
- Aucune absence définitive avant validation.
- Appel manuel avec IA indisponible.
- Mesure du temps de traitement et de la mémoire.
- Calibration sur un jeu distinct du jeu de test final.

Commandes :

    python -m pip check
    python -m pytest -q
    flutter analyze
    flutter test

## 20. Tâches complémentaires

Les tâches suivantes doivent être suivies collectivement ; certaines disposent déjà de code proposé (voir section 24) :

- Capture vidéo Flutter.
- Adaptation des contrats publics et des interfaces backend.
- Suppression des médias temporaires.
- Mise à jour du statut d'enrôlement facial dans Flutter : personne 3, en coordination avec la personne 2 ; suivi collectif.
- Connexion des résultats IA aux écrans Flutter.
- Validation réelle de l'appel facial.
- Tests complets des deux parcours.

## 21. Validation collective

Avant le développement parallèle, valider :

- Les signatures des modules.
- Le format et la durée de la vidéo.
- La fréquence d'extraction des frames.
- Les limites de taille et de décodage.
- La politique de nettoyage temporaire.
- Les seuils de qualité.
- La méthode de comparaison.
- Les modifications du contrat API.
- Les responsabilités complémentaires.

Les contrats Firestore existants restent inchangés.

Ce document décrit une architecture cible et non un moteur IA déjà opérationnel.


## 22. Interfaces complémentaires des modules

Les classes Frame, Visage, Observation et Proposition sont définies uniquement dans `app/ai/types.py`. Les autres modules les importent depuis `.types`. Les annotations NumPy et PyTorch peuvent utiliser `TYPE_CHECKING` et `from __future__ import annotations` afin de ne pas charger les bibliothèques IA lors du démarrage du backend.

### Enrôlement — Personne 2

Dans `enrolement.py` :

```python
def preparer_reference(photos: list[Fichier]) -> np.ndarray:
    ...
```

Cette fonction calcule une référence de 512 dimensions à partir des photos. Elle ne constitue pas à elle seule un enrôlement réussi : les contrôles d'autorisation, de consentement et l'écriture atomique restent obligatoires. La personne 2 réalise la persistance en coordination avec la personne 3.

### Intégration des services — Personnes 3 et 4

`service_visage.py` expose la classe `ServiceVisage` avec `enroler_visage` et `reconnaitre` (personne 3, enrôlement avec personne 2).

`service_voix.py` expose la classe `ServiceVoix` avec `enroler_voix` et `reconnaitre_voix` (personne 4).

Les quatre méthodes conservent exactement les signatures de la section 12. `service.py` expose `ServiceIA`, façade commune du protocole `IAService` :

```python
class ServiceIA:
    def __init__(
        self,
        service_visage: ServiceVisage | None = None,
        service_voix: ServiceVoix | None = None,
    ):
        ...
```

La façade délègue les quatre méthodes à leur service respectif. La cinquième méthode, `reconnaitre_combinee`, retourne HTTP 503 jusqu'à son implémentation collective. Les services non implémentés retournent également HTTP 503. `registre.py` conserve `IAIndisponible` par défaut jusqu'au raccordement validé dans `main.py`. Aucun changement des signatures publiques n'est nécessaire pour cette séparation.

### Voix — Personne 4

Dans `voix.py` :

```python
def extraire_embedding(audio: bytes) -> np.ndarray:
    ...

def comparer_voix(
    observations: list[np.ndarray],
    etudiants_ids: list[str],
    references: dict[str, np.ndarray],
    seuil_present: float = 0.75,
    seuil_verifier: float = 0.55,
) -> list[Proposition]:
    ...
```

### Fusion — Personnes 3 et 4 (ultérieurement)

Dans `fusion.py` :

```python
def fusionner(
    resultats_visage: list[Proposition],
    resultats_voix: list[Proposition],
    poids_visage: float = 0.6,
    poids_voix: float = 0.4,
) -> list[Proposition]:
    ...
```

Ces signatures internes sont proposées pour validation collective. Les fonctions non implémentées lèvent `NotImplementedError` ; elles ne doivent pas être exposées directement comme moteur opérationnel.

## 23. Infrastructure Flutter et raccordement des résultats

| Fichier sous mobile/lib/ | Rôle |
|---|---|
| core/config/app_config.dart | USE_MOCK=false par défaut |
| core/camera/f9_video_screen.dart | Capture et envoi multipart de la vidéo |
| core/camera/f9_camera.dart | Capture photo d'enrôlement conservée |
| core/camera/f9_capture_screen.dart | Parcours photo d'enrôlement conservé ; raccordement du résultat réel par la personne 3 |
| features/admin/presentation/enrolement_screen.dart | Actualisation du statut facial par la personne 3 |
| features/prof/presentation/camera_screen.dart | Sélection du parcours vidéo professeur |
| features/prof/data/reconnaissance_mapper.dart | Conversion des propositions API en FaceMatch |
| features/prof/application/appel_controller.dart | Gestion des statuts et validation explicite |
| features/prof/presentation/results_screen.dart | Affichage, correction et validation des propositions |
| core/models/api_models.dart | Réutilisation des modèles Reconnaissance et ValiderResultat |

Signature de l'adaptateur Dart :

```dart
List<FaceMatch> convertirReconnaissance(
  Reconnaissance reconnaissance,
  List<Etudiant> etudiants,
);
```

L'adaptateur doit rejeter les identifiants extérieurs au groupe, les doublons et les statuts absent produits par l'IA. Un étudiant sans proposition reste non_reconnu. Vérifier également la séance, le mode et les statuts reçus avant application. Une distance n'est pas un pourcentage de confiance.

Le contrôleur applique les propositions, conserve la liste complète du groupe et interdit la validation tant qu'un statut reste incertain. L'écran des résultats doit permettre de marquer explicitement présent ou absent, y compris pour les non reconnus. Attendre le succès du véritable endpoint de validation avant d'afficher la confirmation. En cas d'échec, conserver les corrections et permettre une nouvelle tentative.

## 24. État de préparation et critères avant fusion Git

| Étape | État de livraison du code proposé |
|---|---|
| Mode réel par défaut | Code fourni, à vérifier |
| Capture et réception vidéo | Code fourni, à compiler et tester |
| interfaces.py | Adaptation proposée, imports et contrats métier à vérifier |
| registre.py | Compatible sans modification obligatoire |
| types.py | Code fourni |
| Modules IA | Squelettes fournis, algorithmes à développer |
| Séparation ServiceVisage / ServiceVoix | Code proposé, présence sur la branche et tests à confirmer |
| Résultats Flutter | Adaptateur fourni, raccordement à terminer |
| Enrôlement facial Flutter | Capture et envoi existants ; traitement de la réponse et actualisation à terminer par la personne 3 |
| Validation finale | Contrôleur proposé, écran à adapter et compatibilité à vérifier |
| Tests | Non exécutés dans le cadre de cette livraison |
| Fusion Git | Non confirmée |

Avant fusion de `feature/ia-video-preparation` vers `feature/ia-integration`, vérifier les imports Python, les signatures métier existantes, la compilation Flutter, les tests du contrat multipart, le comportement 503, le nettoyage des médias et la non-régression de l'appel manuel et de l'enrôlement photo.

```powershell
# Depuis backend, dans l'environnement Python approprié
python -m compileall app
python -m pytest -v

# Depuis mobile
flutter pub get --offline
flutter analyze
flutter test
```

Utiliser `flutter pub get` avec Internet si le cache local est incomplet. La personne 4 peut développer le vocal indépendamment du facial. La personne 1 peut commencer ses tests unitaires de video.py et detection.py avec des vidéos de test consenties sans attendre l'intégration Flutter. Les autres membres peuvent travailler sur les interfaces communes validées. Aucun résultat IA fictif ne doit être présenté comme réel.
