# SmartAttendance — Contrat technique IA

**Version 1.0 — proposition à valider collectivement**  
Base : branche `feature/frontend-mobile`, dépôt `alhyanemohamed11/SmartAttendance`.  
Complément à `CONTRAT_API.md`, `CONTRAT_FIRESTORE.md` (à la racine du dépôt) et `REPARTITION_TACHES_IA.md`. Les contrats API et Firestore existants priment sur ce document. Les interfaces internes proposées ci-dessous ne sont pas encore implémentées.

## 1. Périmètre et responsabilités

| Membre | Entrée | Sortie / responsabilité |
|---|---|---|
| IA1 | Image encodée | Visages détectés et tenseurs préparés |
| IA2 | Tenseurs IA1 | Embeddings 512D, enrôlement et stockage de référence |
| IA3 | Embeddings temporaires et références du groupe | Propositions de reconnaissance |
| IA4 | Requêtes FastAPI, modules IA1–3 | Orchestration, intégration, puis voix et fusion |

Les cinq tâches complémentaires restent non attribuées (§12). Priorité : facial complet, puis voix, puis combiné. Aucun membre ne modifie seul les interfaces communes, les poids du modèle ou les schémas publics.

## 2. État vérifié et points de raccordement

- `backend/app/services/interfaces.py` définit `Fichier` et `IAService` ; conserver ces signatures.
- `backend/app/routers/ia.py` reçoit les fichiers multipart, contrôle nombre/taille/type et consentement ; appelle `services.ia`.
- `backend/app/services/registre.py` fournit `IAIndisponible` (503) ; `services/metier/__init__.py` conserve ce service par défaut. `app/main.py:create_app` construit les services et accepte leur injection pour les tests.
- `backend/app/schemas/ia.py`, `communs.py`, `seances.py` fixent les réponses, énumérations et validation finale.
- `backend/app/repositories/depot.py` expose `Depot`, `Lot`, `FirestoreDepot`, `MemoireDepot`. `profils.py` exclut déjà `embedding_visage` des lectures ordinaires.
- `mobile/lib/core/camera/f9_capture_screen.dart` envoie les photos mais n'exploite pas encore les résultats. `appel_controller.dart` remplace actuellement la liste de statuts lors de l'analyse et convertit les non-présents en absents à la finalisation : à corriger pour le parcours réel.
- Les contrats existants mentionnent des stubs `backend/app/ia/` ; le raccordement réellement observé passe par `IAIndisponible`. Ne pas supposer que le moteur existe.

## 3. Architecture et environnement communs

Proposition d'organisation (nouveaux fichiers, à approuver) :

```text
backend/app/ia/
  types.py          # structures partagées, revue commune
  detection.py      # IA1
  embeddings.py     # IA2
  enrolement.py     # IA2
  reconnaissance.py # IA3
  service.py        # IA4, implémente IAService
  voix.py           # IA4, phase 2
  fusion.py         # IA4, phase 3
backend/tests/test_ia_*.py
```

Respecter `backend/requirements-ai.txt` : Python 3.11/3.12 CPU, torch 2.2.2+cpu, torchvision 0.17.2+cpu, facenet-pytorch 2.6.0, Pillow 10.2.0, OpenCV 4.11.0.86, NumPy 1.26.4, SciPy 1.13.1. FaceNet `InceptionResnetV1(pretrained='vggface2')`, 512D ; pas d'entraînement par étudiant. Installer également les dépendances backend existantes ; vérifier `pip check` dans un environnement propre. Les versions n'ont pas été installées/testées ici.

Charger les modèles une fois par processus, mode `eval()`, inférence sans gradients. Ne pas bloquer la boucle async FastAPI : exécuter le service synchrone dans un thread de travail borné, limiter la concurrence et mesurer la mémoire. Préserver le démarrage et l'appel manuel si les poids IA sont indisponibles. Ne pas télécharger les poids à chaque requête.

## 4. Interface IA1 → IA2 : détection

Interfaces Python proposées (annotations à implémenter dans les modules indiqués) :

```python
@dataclass(frozen=True)
class Visage:
    photo_index: int
    visage_index: int
    bbox: tuple[int, int, int, int]
    probabilite_detection: float
    tenseur: torch.Tensor

# detection.py
def detecter(contenu: bytes, photo_index: int) -> list[Visage]: ...
```

- Entrée : `Fichier.contenu` (bytes JPEG/PNG), index photo à partir de 0. Décoder réellement le contenu ; MIME/extension seuls ne suffisent pas. Corriger orientation EXIF une seule fois ; RGB (OpenCV BGR → RGB si utilisé). Limiter les dimensions décodées et refuser les images corrompues/vides.
- MTCNN `keep_all=True`, `image_size=160`, `post_process=True`. Sortie CPU float32, CHW `(3,160,160)`, standardisation MTCNN `(pixel-127.5)/128` une seule fois. Aucun redimensionnement/normalisation supplémentaire par IA2. Le recadrage MTCNN ne constitue pas à lui seul un alignement géométrique par landmarks ; si ajouté, l'appliquer identiquement aux deux parcours et recalibrer.
- bbox `(x1,y1,x2,y2)` en pixels de l'image orientée, bornée, x2/y2 exclusifs. Probabilité finie [0,1] : qualité de détection, pas probabilité d'identité.
- Ordre stable des visages (par bbox, puis index). Détection sans visage : liste vide. Erreur de décodage : erreur explicite, jamais liste vide silencieuse. Les seuils qualité (flou, taille, confiance) sont configurés et validés sur données de test ; ne pas les confondre avec les seuils d'identité.
- Enrôlement : exactement un visage détecté par photo avant filtrage qualité ; zéro → 422 `aucun_visage`, plusieurs → 422 `plusieurs_visages`. Un visage de qualité insuffisante → 422 `validation_echouee` avec message explicite. Appel : plusieurs visages autorisés ; ignorer les visages inutilisables sans inventer d'identité.

## 5. Interface IA2 → IA3 : embeddings

```python
@dataclass(frozen=True)
class Observation:
    photo_index: int
    visage_index: int
    embedding: np.ndarray

# embeddings.py
def extraire(visages: list[Visage]) -> list[Observation]: ...
def reference(observations: list[Observation]) -> np.ndarray: ...
```

- Entrée : batch N×3×160×160 constitué des tenseurs IA1 ; sortie une observation par visage dans le même ordre, aucune suppression silencieuse. Liste vide → liste vide.
- Embedding : `np.ndarray` float32, shape `(512,)`, valeurs finies, norme L2 égale à 1 (tolérance 1e-4). Rejeter vecteur nul, NaN, Inf ou dimension incorrecte. Même poids, même pipeline pour référence et appel.
- Le contrat Firestore autorise **un seul vecteur de 512 valeurs par étudiant**. Proposition interne : moyenne des embeddings valides d'enrôlement puis normalisation L2 ; rejeter moyenne nulle. Ne pas stocker une liste de vecteurs ni créer une collection faciale supplémentaire. Vérifier la cohérence entre photos et l'identité déclarée par l'administrateur ; en cas de doute refuser et refaire la capture.
- Sérialisation Firestore : `embedding.astype(float).tolist()` ; lecture : convertir en float32 et valider. Ne jamais retourner les vecteurs au mobile.
- Figer et documenter version des poids, prétraitement et méthode d'agrégation. Un changement incompatible impose ré-enrôlement/migration ; aucun mélange de références. Aucun nouveau champ Firestore sans accord.

## 6. Enrôlement facial (IA2 + orchestration IA4)

Compte étudiant créé d'abord ; UID Firebase Auth commun à `utilisateurs/{uid}` et `etudiants/{uid}`. L'admin capture 1–5 photos avec consentement écrit. La route vérifie `consentement=true`, mais le service doit encore vérifier étudiant existant, rôle étudiant, compte actif et autorisation admin. Le contrat Firestore exige consentement vrai avant enrôlement : enregistrer le consentement explicite avant la génération, avec date UTC ; ne jamais le déduire de la seule existence d'un compte. En cas d'échec, ne pas marquer enrôlé ni remplacer une référence valide. Vérifier de nouveau consentement/activité avant commit (transaction ou préconditions Firestore pour éviter une course avec révocation/désactivation).

Écriture de référence dans `etudiants/{uid}` :

| Champ existant | Valeur |
|---|---|
| `embedding_visage` | list<float> de 512 valeurs |
| `consentement_biometrique` | true |
| `consentement_le` | Timestamp UTC du consentement |
| `enrole_visage` | true après succès seulement |
| `enrole_visage_le` | Timestamp UTC du succès |

Mettre à jour la référence et le statut dans une opération atomique avec journal `type=enrolement`, `action=enrolement.visage` sans biométrie. Utiliser `Lot.maj` et `Depot.appliquer` pour les écritures groupées ; un batch seul ne protège pas les lectures concurrentes (`FirestoreDepot.verrou()` n'est pas un verrou distribué). Prévoir ré-enrôlement par remplacement atomique, révocation et suppression de la référence avec remise à false du statut ; modalités de révocation à valider avec l'équipe. Ne pas modifier les autres champs étudiant. Les photos ne sont jamais persistées.

Réponse publique `EnrolementOut` :

```json
{"etudiant_id":"uid123","modalite":"visage","enrole":true,"nb_echantillons":3,"qualite":null}
```

`nb_echantillons` = photos acceptées, `qualite` nullable tant qu'aucune métrique qualité commune n'est validée. Réponse de succès uniquement après commit.

## 7. Interface IA3 → IA4 : reconnaissance

```python
# reconnaissance.py
@dataclass(frozen=True)
class Proposition:
    etudiant_id: str
    statut: StatutIA
    score: float | None

def comparer(
    observations: list[Observation],
    etudiants_ids: list[str],
    references: dict[str, np.ndarray],
    seuil_bas: float,
    seuil_haut: float,
) -> list[Proposition]: ...
```

IA3 charge les références via `Depot` (projection explicite des champs nécessaires) ou reçoit ces références de son adaptateur de données. IA4 vérifie professeur propriétaire, séance existante non validée et fournit la liste complète des étudiants actifs du groupe issue des mêmes règles que le service d'appel. Les références sont limitées à ce groupe, comptes actifs, consentement valide et enrôlement valide. Les étudiants non enrôlés restent dans la liste des propositions, sans score. Référence corrompue : exclure et signaler techniquement sans divulguer de biométrie ; jamais de présence inventée.

Distance euclidienne L2 sur vecteurs normalisés, domaine [0,2]. Lire les paramètres une fois par requête via `ParametresMetier.valeurs()` : `seuil_bas`, `seuil_haut`. Défauts documentés 0.90 et 1.10, à calibrer ; contraintes existantes 0.5 ≤ bas < haut ≤ 1.5.

- d ≤ bas : `present` (proposition seulement).
- bas < d ≤ haut : `a_verifier`.
- d > haut ou aucun candidat retenu : `non_reconnu`, score null si aucun candidat.
- Un visage ne peut correspondre qu'à un étudiant ; un étudiant au plus une fois par photo. Proposition : affectation bipartite avec candidats au-delà du seuil haut interdits et possibilité de non-affectation (Hungarian avec cases fictives). Ne pas forcer un match. Cas ambigus → `a_verifier` ou non-affectation ; marge d'ambiguïté à calibrer. Fusion multi-photos par UID, meilleur score admissible, sans compter deux fois un étudiant ; conflit d'identité non résolu → vérification humaine.
- Une entrée par étudiant actif du groupe, ordre stable (ordre de la liste d'appel), aucun UID étranger, jamais `absent`. Les visages inconnus ne deviennent pas de faux UID. Aucun embedding temporaire ni photo enregistré. Aucun effet d'écriture sur absences ou séance pendant la reconnaissance.
- `nb_visages_detectes` compte les détections sur toutes les photos, pas les identités uniques. `nb_photos` = nombre de photos reçues et traitées. Zéro visage : propositions non_reconnu, pas d'absence automatique.

```json
{"seance_id":"s2","mode":"visage","metrique":"distance_euclidienne","seuils":{"bas":0.9,"haut":1.1},"nb_photos":2,"nb_visages_detectes":3,"resultats":[{"etudiant_id":"uid123","statut":"present","score":0.52},{"etudiant_id":"uid456","statut":"non_reconnu","score":null}]}
```

## 8. Interface publique FastAPI (existante, à préserver)

Toutes les routes sont POST multipart/form-data, Bearer Firebase ID token ; le backend contrôle rôle et accès aux ressources.

| Route | Rôle | Champs |
|---|---|---|
| `/api/enrolement/visage` | admin | etudiant_id, consentement=true, photos ×1–5 |
| `/api/reconnaissance` | professeur | seance_id, photos ×1–5 |
| `/api/enrolement/voix` | admin | etudiant_id, consentement=true, audios ×1–5 |
| `/api/reconnaissance/voix` | professeur | seance_id, audios ×1–10 |
| `/api/reconnaissance/combinee` | professeur | seance_id, photos ×1–5, audios ×1–10 |

Photos JPEG/PNG ≤ 8 MiB chacune ; audios wav/m4a/mp3/ogg/aac ≤ 10 MiB chacun. Champs répétés `photos`/`audios`, pas JSON/base64. Limiter aussi la taille totale du corps et les pixels décodés. `UploadFile` peut utiliser un fichier temporaire spoolé par le framework : la promesse de non-écriture disque exige une vérification/configuration spécifique ; fermer les uploads même en erreur, aucun fichier persistant. Délai client contractuel IA 30 s, connexion 15 s ; mesurer avant toute modification.

Conserver exactement les signatures synchrones `IAService` :

```python
def enroler_visage(self, demandeur: Profil, etudiant_id: str, photos: list[Fichier]) -> EnrolementOut: ...
def reconnaitre(self, demandeur: Profil, seance_id: str, photos: list[Fichier]) -> ReconnaissanceOut: ...
def enroler_voix(self, demandeur: Profil, etudiant_id: str, audios: list[Fichier]) -> EnrolementOut: ...
def reconnaitre_voix(self, demandeur: Profil, seance_id: str, audios: list[Fichier]) -> ReconnaissanceOut: ...
def reconnaitre_combinee(self, demandeur: Profil, seance_id: str, photos: list[Fichier], audios: list[Fichier]) -> ReconnaissanceOut: ...
```

`Fichier(nom: str, type_mime: str, contenu: bytes)` existe déjà. IA4 injecte le service dans `Services.ia`, réutilise `Contexte`, garde les routes et schémas existants. Les modalités non implémentées restent en 503, sans faux succès. Respecter `IA_FORCE_UNAVAILABLE` prévu par le contrat API ; vérifier son câblage effectif.

| HTTP | code | Situation |
|---|---|---|
| 401 | selon contrat auth existant | jeton absent/invalide |
| 403 | acces_refuse | rôle ou ressource interdits |
| 404 | introuvable | étudiant/séance inexistants |
| 409 | seance_deja_validee | séance clôturée |
| 413 | fichier_trop_volumineux | taille excessive |
| 415 | type_media_invalide | format interdit |
| 422 | validation_echouee | entrée invalide / qualité insuffisante |
| 422 | consentement_requis | consentement absent |
| 422 | aucun_visage / plusieurs_visages | enrôlement invalide |
| 503 | service_ia_indisponible | moteur indisponible |

Format strict `{"code":"...","message":"..."}` via `ApiError`. Ne pas exposer traces, vecteurs, fichiers ou secrets. Erreurs métier attendues ne doivent pas être converties indistinctement en 503.

## 9. Flutter et validation finale

En mode réel (`USE_MOCK=false`), ouvrir la caméra au choix facial, réserver l'écran indisponible aux erreurs réelles. Exploiter le JSON renvoyé par `envoyerPhotosF9`, rafraîchir les données d'enrôlement après succès, ne pas utiliser les providers factices pour déclarer un étudiant enrôlé. Vérifier l'accès à l'enrôlement depuis la liste admin.

Appel : charger `GET /api/seances/{id}/appel`, associer les résultats par UID à la liste complète, afficher le score comme distance (plus petit = meilleur), permettre au professeur de confirmer/corriger tous les cas. Ne pas convertir automatiquement `non_reconnu`/`a_verifier` en absent. Brouillon via `PUT /api/seances/{id}/appel` (mode, statuts), validation via `POST /api/absences/valider` :

```json
{"seance_id":"s2","mode":"visage","statuts":[{"etudiant_id":"uid123","statut":"present","score":0.52},{"etudiant_id":"uid456","statut":"absent","score":null}]}
```

Liste exacte des étudiants actifs du groupe, sans doublons, uniquement `present`/`absent` après décision explicite du professeur. Score optionnel, ne pas fabriquer un score pour une décision manuelle. Le service existant crée les absences, clôture et notifie ; ne pas dupliquer cette logique. Actualiser les écrans après succès réel ; échec réseau → pas de succès local. Appel manuel toujours accessible.

## 10. Voix et fusion (phases ultérieures)

`requirements-ai.txt` prévoit SpeechBrain 1.0.3, ECAPA-TDNN `speechbrain/spkrec-ecapa-voxceleb`, torchaudio 2.2.2+cpu, Silero VAD. Proposition : décodage réel, mono 16 kHz float32, VAD, rejet silence/bruit excessif, vecteur 192D normalisé, agrégation moyenne puis L2. Tester les formats acceptés (MP3/M4A/AAC peuvent nécessiter un décodeur supplémentaire). Pas de conservation audio. Référence `empreintes_voix/{uid}` : `etudiant_id`, `embedding` (192 floats), `modele`, `nb_echantillons`, `cree_le`, `maj_le` ; conserver date création au remplacement. Consentement obligatoire.

Cosinus plus grand = meilleur ; seuils `voix_seuil_present` (défaut .75), `voix_seuil_verifier` (.55). Une entrée par étudiant, score null si aucun candidat. Ne pas traiter un enregistrement de groupe comme un locuteur unique sans segmentation validée. Fusion : `confiance_fusion` [0,1], poids `poids_visage`/`poids_voix` (défauts .6/.4, somme 1). Ne pas moyenner directement distance et cosinus. Calibrer chaque score vers une échelle commune, fixer seuils de fusion et règle de modalité manquante avec l'équipe ; en cas de contradiction ou preuve insuffisante, vérification humaine. Aucun mode combiné opérationnel avant validation de ces décisions. Réponse `ReconnaissanceOut` avec mode `voix` ou `combine`, métrique `similarite_cosinus` ou `confiance_fusion`, seuils `{present, verifier}`.

## 11. Sécurité et tests d'acceptation

Pas de photos/audio/embeddings temporaires en base, logs, traces, fixtures Git ou réponses. Embeddings de référence = données biométriques sensibles, accès serveur uniquement, HTTPS, IAM minimal, consentement et procédure de révocation. Firestore rules refusent les accès directs du mobile ; Admin SDK contourne ces règles, donc contrôles backend obligatoires. Utiliser données synthétiques ou volontaires consentants pour les tests ; ne pas committer leurs images. Prévoir alternative manuelle et vérifier les risques de présentation d'une photo (pas de garantie anti-spoofing dans le moteur proposé).

| Test à exécuter | Critère |
|---|---|
| IA1 | JPEG/PNG valides, RGB, orientation, tenseur exact ; zéro/multi visage, image invalide, limite taille |
| IA2 | 512D fini normalisé ; même image même pipeline ; agrégation ; échec sans écriture partielle |
| IA3 | bornes exactes des seuils, doublons, inconnus, ambiguïtés, multi-photos, références invalides, aucun visage |
| API | schémas exacts, rôles, consentement, séance étrangère/clôturée, 503, pas de fuite biométrique |
| Firestore | UID correct, référence 512D, statut atomique, journal, ré-enrôlement, révocation, isolation groupe |
| E2E enrôlement | création compte → caméra → API → Firestore → rafraîchissement UI ; refus sans consentement |
| E2E appel | caméra → propositions complètes → correction → validation réelle → historique étudiant ; aucune absence avant validation |
| Non-régression | appel manuel avec IA désactivée, tests backend existants, Flutter analyze/test |
| Performance | mesurer temps froid/chaud, 1–5 photos, mémoire, concurrence, délai client 30 s |
| Précision | jeux séparés calibration/test, FAR/FRR, faux positifs/négatifs, éclairage et distance ; seuils validés avant déploiement |

Commandes proposées depuis `backend/` : `python -m pip check`, `python -m pytest -q` ; depuis `mobile/` : `flutter analyze`, `flutter test`. Exécuter également les tests émulateurs Firebase et les parcours sur téléphone réel. Adapter les tests de stub 503 pour couvrir IA désactivée ET moteur injecté, sans supprimer la couverture existante.

## 12. Tâches complémentaires — responsable non attribué

| Tâche | Critère de livraison |
|---|---|
| Suppression des photos temporaires | nettoyage mobile/serveur en succès, erreur, annulation ; contrôle du spool |
| Mise à jour du statut d'enrôlement | cohérence atomique référence/statut/date, UI rafraîchie |
| Connexion des résultats IA aux écrans Flutter | réponses réelles, navigation et erreurs, liste complète |
| Validation réelle de l'appel facial | confirmation professeur, endpoint existant, aucune absence automatique |
| Tests complets des deux parcours | preuves E2E et non-régression, émulateur et appareil réel |

Aucune de ces cinq tâches n'est attribuée à un membre par ce contrat ; attribution collective avant intégration.

## 13. Validation collective et traçabilité

Avant développement, approuver les noms internes proposés, la moyenne normalisée, la politique d'ambiguïté, les seuils qualité, le traitement des fichiers temporaires, la révocation, les règles de fusion et les responsables non attribués. Les seuils par défaut ne sont pas des résultats de calibration. Toute modification publique doit être synchronisée avec `CONTRAT_API.md`, `CONTRAT_FIRESTORE.md`, Pydantic et Dart dans une PR revue par les membres concernés. Utiliser des fixtures synthétiques communes et tests d'interface avant fusion.

Sources vérifiées statiquement : contrats racine §5 API et §2/§5 Firestore ; `backend/requirements-ai.txt` ; `backend/app/routers/ia.py` ; `schemas/{ia,communs,seances,divers,absences}.py` ; `services/{interfaces,registre}.py` ; `services/metier/{__init__,commun,parametres,utilisateurs}.py` ; `repositories/{depot,profils}.py` ; `app/main.py` ; écrans caméra et contrôleur d'appel Flutter. Répartition IA locale fournie. Dépôt : https://github.com/alhyanemohamed11/SmartAttendance/tree/feature/frontend-mobile

Limites : revue statique ciblée des interfaces et chemins critiques, pas relecture exhaustive de chaque fichier du dépôt ni snapshot de commit unique ; aucun test d'exécution, modèle chargé ou accès Firebase réel. Les nouvelles signatures internes sont des propositions, pas du code existant. Le contrat ne garantit pas encore la précision ni le fonctionnement E2E. Aucune modification GitHub effectuée.
