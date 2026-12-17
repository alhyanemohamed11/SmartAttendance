# IA — Personne 2 : embeddings FaceNet et enrôlement facial

Fichiers : `backend/app/ai/embeddings.py`, `backend/app/ai/enrolement.py`.
Tests : `backend/tests/test_p2_embeddings.py`, `backend/tests/test_p2_enrolement.py`.
Essai avec de vraies photos : `backend/scripts/essai_p2.py`.

## 1. Ce que fait le code

```
photos (1 à 5)
  → detection.detecter (P1)        exactement 1 visage par photo
  → embeddings.extraire            FaceNet VGGFace2 → 512 valeurs, norme 1
  → verifier_coherence             toutes les photos = même personne
  → embeddings.reference           moyenne normalisée L2
  → EnrolementVisage.enroler       écriture atomique dans etudiants/{uid}
```

| Fonction | Rôle |
|---|---|
| `embeddings.extraire(visages)` | Une `Observation` par visage, même ordre, mêmes index. Modèle chargé une seule fois, mode eval, `inference_mode`. Tenseur MTCNN utilisé tel quel (pas de 2e normalisation). Liste vide → liste vide. Embedding nul, NaN ou infini → 422. |
| `embeddings.reference(observations)` | Moyenne puis normalisation L2 → float32 (512,). |
| `embeddings.distance(a, b)` | Distance euclidienne (0 à 2), utile à la personne 3. |
| `enrolement.preparer_reference(photos)` | Calcul pur, **aucune écriture**. |
| `EnrolementVisage(ctx).enroler(admin, uid, photos)` | Contrôles + calcul + écriture → `EnrolementOut`. |
| `EnrolementVisage(ctx).revoquer(admin, uid)` | Efface embedding, statut et consentement. |

### Écriture dans `etudiants/{uid}` (un seul lot, avec le journal)

| Champ | Valeur |
|---|---|
| `embedding_visage` | 512 nombres (`embedding.astype(float).tolist()`) |
| `enrole_visage` / `enrole_visage_le` | `true` / maintenant (UTC) |
| `consentement_biometrique` / `consentement_le` | `true` / date du 1er consentement conservée |

Journal : `enrolement.visage`, `enrolement.visage.renouvele` ou
`enrolement.visage.revoque` (uid et nombre de photos, jamais de biométrie).

### Garanties

- Admin actif uniquement (403), étudiant existant (404), compte étudiant actif (422).
- Le consentement (`consentement=true`) est exigé par la route (422 `consentement_requis`).
- Le calcul se fait **avant** toute écriture : si une photo est refusée
  (`aucun_visage`, `plusieurs_visages`, `validation_echouee`), rien n'est écrit
  et l'ancienne référence reste.
- L'étudiant est revérifié juste avant l'écriture (compte désactivé entre-temps → 422).
- Succès renvoyé seulement après relecture de l'écriture.

## 2. Branchement par la personne 3

Dans `ServiceVisage`, recevoir le `Contexte` des services métier puis :

```python
from .enrolement import EnrolementVisage

def enroler_visage(self, demandeur, etudiant_id, photos):
    return EnrolementVisage(self.ctx).enroler(demandeur, etudiant_id, photos)
```

`test_route_enrolement` montre ce branchement de bout en bout à travers l'API.

## 3. Tester

Python **3.11 ou 3.12** obligatoire (torch 2.2.2 de `requirements-ai.txt`).

```bash
cd backend
source .venv/bin/activate
pip install -r requirements-ai.txt
```

| Commande | Ce qui est testé |
|---|---|
| `pytest tests/test_p2_embeddings.py tests/test_p2_enrolement.py -v` | Tout, avec modèle simulé (rapide, sans Internet) |
| `P2_MODELE_REEL=1 pytest tests/test_p2_embeddings.py -k vrai -v` | Le vrai FaceNet (télécharge ≈ 110 Mo la 1re fois) |
| `FIRESTORE_EMULATOR_HOST=127.0.0.1:8085 pytest tests/test_p2_enrolement.py -k firestore -v` | L'écriture réelle dans Firestore (émulateur lancé) |
| `python -m scripts.essai_p2 moi1.jpg moi2.jpg moi3.jpg --comparer ami.jpg` | Vraies photos, sans Firebase |

Lecture des distances de `essai_p2` : même personne ≈ 0,1 à 0,9 ;
personnes différentes ≈ 1,1 et plus. Les seuils de reconnaissance
(`bas`, `haut`) sont calibrés par la personne 3.

## 4. Limites connues

- `SEUIL_COHERENCE = 1,25` ne refuse que des photos **clairement** de
  personnes différentes (deux personnes qui se ressemblent peuvent passer).
- `FirestoreDepot.verrou()` ne verrouille pas entre plusieurs serveurs :
  avec un seul serveur FastAPI, pas de problème.
