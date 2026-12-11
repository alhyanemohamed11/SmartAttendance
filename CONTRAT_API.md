# Contrat API – SmartAttendance

Backend FastAPI. Préfixe `/api`. Documentation générée : `/docs` et `/openapi.json`
(désactivables en production avec `ENABLE_DOCS=false`).
Modèle de données : voir `CONTRAT_FIRESTORE.md`.

## 1. Conventions générales

| Sujet | Règle |
|---|---|
| Authentification | `Authorization: Bearer <ID token Firebase>` sur toutes les routes sauf `GET /health` |
| Identité | Le mobile se connecte avec Firebase Auth (email + mot de passe), récupère l'ID token et l'envoie à l'API. FastAPI le vérifie avec le Firebase Admin SDK, puis lit `utilisateurs/{uid}` (rôle, `actif`) |
| Rôles | `A` = admin, `P` = professeur, `E` = étudiant |
| Format | JSON UTF-8, champs `snake_case`. Dates en ISO 8601 UTC (`2026-12-11T08:30:00Z`) |
| Pagination | listes = tableaux JSON ; paramètres `limit` (défaut 100, max 500) et `offset` (défaut 0) |
| Délais client | 15 s pour la connexion ; 30 s pour les endpoints IA |
| Fichiers (IA) | photos JPEG/PNG ≤ 8 Mo, 1 à 5 par requête ; audios wav/m4a/mp3/ogg/aac ≤ 10 Mo. Traités en mémoire, jamais conservés |
| Embeddings | jamais présents dans une réponse |

### 1.1 Format d'erreur uniforme

Toutes les erreurs (y compris validation Pydantic, 404 et 500) renvoient exactement deux clés :

```json
{ "code": "seance_deja_validee", "message": "L'appel de cette séance est déjà validé." }
```

| HTTP | `code` | Cas |
|---|---|---|
| 400 | `requete_invalide` | corps ou paramètre illisible |
| 401 | `non_authentifie` | en-tête Bearer absent |
| 401 | `token_invalide` / `token_expire` | jeton refusé par Firebase |
| 403 | `compte_desactive` | `actif=false` |
| 403 | `profil_introuvable` | UID Firebase sans document `utilisateurs` |
| 403 | `acces_refuse` | rôle insuffisant ou ressource d'un autre utilisateur |
| 404 | `introuvable` | ressource inexistante |
| 409 | `conflit` (générique), `email_existant`, `matricule_existant`, `code_existant`, `affectation_existante`, `affectation_inexistante`, `conflit_horaire`, `seance_deja_validee`, `reclamation_existante`, `reclamation_deja_traitee`, `absence_non_reclamable`, `ressource_referencee` | règles d'intégrité |
| 413 | `fichier_trop_volumineux` | taille dépassée |
| 415 | `type_media_invalide` | format de fichier refusé |
| 422 | `validation_echouee` | champ invalide ; `appel_incomplet`, `statut_non_final`, `etudiant_hors_groupe`, `consentement_requis`, `aucun_visage`, `plusieurs_visages`, `audio_invalide` |
| 500 | `erreur_interne` | erreur serveur (détail uniquement dans les logs) |
| 503 | `service_ia_indisponible` | moteur IA indisponible → **le mobile bascule vers l'appel manuel** |

## 2. Règles métier transverses

1. **L'IA ne valide jamais seule une absence.** Les routes `/api/reconnaissance*` ne font que *proposer* ; seul `POST /api/absences/valider`, appelé par le professeur propriétaire de la séance, crée les absences.
2. **L'appel manuel reste toujours disponible** : aucune route d'appel manuel ne dépend du service IA.
3. **Un professeur n'accède qu'à ses séances** ; **un étudiant qu'à ses propres absences, réclamations et notifications**.
4. **Les embeddings ne sont jamais renvoyés** : les schémas de réponse sont explicites (aucun `dict` brut Firestore n'est retourné).
5. **Actions sensibles journalisées** : création / désactivation de compte, modification du référentiel, validation d'appel, enrôlement, traitement de réclamation, modification des paramètres, ouverture de session.

## 3. Routes

### 3.1 Session

| Méthode | Chemin | Rôles | Description |
|---|---|---|---|
| GET | `/health` | public | `{ "status": "ok" }` |
| POST | `/api/session` | A P E | Vérifie le jeton, renvoie le profil (`UtilisateurOut`). Appelé juste après la connexion Firebase |
| GET | `/api/me` | A P E | Profil courant (restauration de session au démarrage) |

### 3.2 Utilisateurs

| Méthode | Chemin | Rôles | Description |
|---|---|---|---|
| GET | `/api/utilisateurs?role=&q=&groupe_id=&actif=` | A | Liste |
| POST | `/api/utilisateurs` | A | Crée le compte Firebase + profil (+ étudiant / professeur) |
| GET | `/api/utilisateurs/{id}` | A | Détail |
| PATCH | `/api/utilisateurs/{id}` | A | Modifie nom, prénom, `actif`, département, groupe, matricule |
| DELETE | `/api/utilisateurs/{id}` | A | Désactivation logique (204) |
| GET | `/api/etudiants?groupe_id=&q=&enrole=` | A, P (ses groupes) | Liste des étudiants avec statut d'enrôlement |

### 3.3 Référentiel

| Méthode | Chemin | Rôles | Description |
|---|---|---|---|
| GET | `/api/filieres` | A P E | Liste |
| POST | `/api/filieres` | A | Crée |
| PATCH / DELETE | `/api/filieres/{id}` | A | Modifie / supprime (409 si référencée) |
| GET | `/api/groupes?filiere_id=` | A P E | Liste |
| POST | `/api/groupes` | A | Crée |
| PATCH / DELETE | `/api/groupes/{id}` | A | |
| GET | `/api/modules?filiere_id=` | A P E | Liste |
| POST | `/api/modules` | A | Crée |
| PATCH / DELETE | `/api/modules/{id}` | A | |
| GET | `/api/affectations?professeur_id=&groupe_id=` | A, P (les siennes) | Liste |
| POST | `/api/affectations` | A | Crée (professeur + module + groupe) |
| DELETE | `/api/affectations/{id}` | A | Supprime (409 si des séances existent) |

### 3.4 Séances et appel

| Méthode | Chemin | Rôles | Description |
|---|---|---|---|
| GET | `/api/seances?date=&du=&au=&statut=&professeur_id=&groupe_id=` | A P E | P : les siennes ; E : celles de son groupe ; A : toutes. `date=YYYY-MM-DD` (fuseau métier). `statut=validee` = historique |
| POST | `/api/seances` | A, P | Crée une séance (voir §4.5) |
| GET | `/api/seances/{id}` | A, P (propriétaire), E (son groupe) | Détail |
| PATCH | `/api/seances/{id}` | A, P (propriétaire) | Modifie salle / horaires (409 si validée) |
| DELETE | `/api/seances/{id}` | A, P (propriétaire) | Supprime (409 si validée) |
| GET | `/api/seances/{id}/appel` | P (propriétaire) | Liste d'appel : séance + étudiants + brouillon éventuel |
| PUT | `/api/seances/{id}/appel` | P (propriétaire) | Enregistre le brouillon de l'appel (manuel ou issu de l'IA) |
| POST | `/api/absences/valider` | P (propriétaire) | **Valide l'appel** : crée les absences, clôt la séance, notifie, journalise |

### 3.5 Absences, accueil étudiant

| Méthode | Chemin | Rôles | Description |
|---|---|---|---|
| GET | `/api/absences?seance_id=&etudiant_id=&statut=` | E (les siennes), P (ses séances), A | Liste |
| GET | `/api/absences/{id}` | E (la sienne), P (sa séance), A | Détail |
| GET | `/api/me/accueil` | E | Données de l'accueil étudiant (assiduité, série, semaine, stats par module, prochaine séance) |

### 3.6 Réclamations

| Méthode | Chemin | Rôles | Description |
|---|---|---|---|
| POST | `/api/reclamations` | E | Dépose une réclamation sur une de ses absences non justifiées |
| GET | `/api/reclamations?statut=` | A (toutes), E (les siennes), P (lecture seule, ses séances) | Liste |
| GET | `/api/reclamations/{id}` | idem | Détail (`id` = `absence_id`) |
| POST | `/api/reclamations/{id}/traiter` | A | Accepte ou refuse |

### 3.7 Notifications, tableau de bord, paramètres

| Méthode | Chemin | Rôles | Description |
|---|---|---|---|
| GET | `/api/notifications?non_lues=true` | A P E | Notifications de l'utilisateur courant |
| POST | `/api/notifications/{id}/lire` | A P E | Marque une notification lue (204) |
| POST | `/api/notifications/lire-tout` | A P E | Tout marquer lu (204) |
| GET | `/api/admin/dashboard` | A | Statistiques globales |
| GET | `/api/admin/journaux?type=` | A | Journal d'activité |
| GET | `/api/parametres` | A, P | Seuils et réglages |
| PUT | `/api/parametres` | A | Modifie les réglages (journalisé) |

### 3.8 IA (contrat figé, implémentations factices au départ)

| Méthode | Chemin | Rôles | Entrée | Sortie |
|---|---|---|---|---|
| POST | `/api/enrolement/visage` | A | multipart | `EnrolementOut` |
| POST | `/api/enrolement/voix` | A | multipart | `EnrolementOut` |
| POST | `/api/reconnaissance` | P | multipart | `ReconnaissanceOut` |
| POST | `/api/reconnaissance/voix` | P | multipart | `ReconnaissanceOut` |
| POST | `/api/reconnaissance/combinee` | P | multipart | `ReconnaissanceOut` |

## 4. Schémas JSON

### 4.1 Utilisateurs

`UtilisateurOut`
```json
{
  "id": "uid123", "email": "y.elidrissi@fstg.ac.ma",
  "prenom": "Yasmine", "nom": "El Idrissi",
  "role": "etudiant", "actif": true,
  "detail": "SIT2 – G1 · SIT24-001",
  "departement": null, "avatar_index": 0,
  "groupe_id": "sit2-g1", "matricule": "SIT24-001",
  "enrole_visage": true, "enrole_voix": false
}
```
`detail` = « groupe · matricule » pour un étudiant, département pour un professeur / admin. `groupe_id`, `matricule`, `enrole_*` valent `null` hors étudiants.

`UtilisateurCreate` (POST)
```json
{
  "email": "prenom.nom@fstg.ac.ma", "prenom": "Prénom", "nom": "Nom",
  "role": "etudiant",
  "mot_de_passe_initial": "optionnel, 8 caractères minimum",
  "departement": "requis pour professeur / admin",
  "matricule": "requis pour étudiant", "groupe_id": "requis pour étudiant",
  "actif": true
}
```
Réponse 201 : `UtilisateurOut` + `"mot_de_passe_temporaire"` (présent **uniquement** si le mot de passe a été généré ; affiché une seule fois, jamais stocké).

`UtilisateurUpdate` (PATCH) : `prenom?`, `nom?`, `actif?`, `departement?`, `groupe_id?`, `matricule?` (l'email n'est pas modifiable).

`EtudiantOut`
```json
{ "id": "uid123", "prenom": "Yasmine", "nom": "El Idrissi", "matricule": "SIT24-001",
  "groupe_id": "sit2-g1", "groupe": "SIT2 – G1", "avatar_index": 0,
  "enrole_visage": true, "enrole_voix": false }
```

### 4.2 Référentiel

```json
// FiliereOut
{ "id": "sit", "code": "SIT", "libelle": "Sécurité IT" }
// GroupeOut
{ "id": "sit2-g1", "code": "SIT2-G1", "libelle": "SIT2 – G1", "filiere_id": "sit",
  "filiere": "Sécurité IT", "annee_universitaire": "2026/2027", "effectif": 24 }
// ModuleOut
{ "id": "sit201", "code": "SIT201", "libelle": "Cryptographie", "filiere_id": "sit",
  "filiere": "Sécurité IT", "heures": 42 }
// AffectationOut
{ "id": "p1__sit201__sit2-g1", "professeur_id": "p1", "professeur": "Pr. K. Benjelloun",
  "module_id": "sit201", "module": "Cryptographie", "groupe_id": "sit2-g1", "groupe": "SIT2 – G1" }
```
Création : `FiliereCreate {code, libelle}`, `GroupeCreate {code, libelle, filiere_id, annee_universitaire}`, `ModuleCreate {code, libelle, filiere_id, heures}`, `AffectationCreate {professeur_id, module_id, groupe_id}`. Le `code` n'est pas modifiable.

### 4.3 Séances

`SeanceOut`
```json
{
  "id": "s1", "module_id": "sit203", "module": "Programmation mobile",
  "groupe_id": "sit2-g1", "groupe": "SIT2 – G1",
  "professeur_id": "p1", "professeur": "Pr. K. Benjelloun",
  "salle": "Salle B12",
  "debut": "2026-12-11T08:30:00Z", "fin": "2026-12-11T10:15:00Z",
  "effectif": 24, "presents": 22, "mode": "manuel", "validee": true
}
```
`presents` et `mode` valent `null` tant que la séance n'est pas validée.

### 4.4 Appel

`GET /api/seances/{id}/appel` → `AppelOut`
```json
{
  "seance": { "...": "SeanceOut" },
  "mode": "visage",
  "etudiants": [
    { "id": "uid123", "prenom": "Yasmine", "nom": "El Idrissi", "matricule": "SIT24-001",
      "avatar_index": 0, "enrole_visage": true, "enrole_voix": false, "statut": "absent" }
  ]
}
```
`statut` = valeur du brouillon, ou `absent` par défaut.

`PUT /api/seances/{id}/appel` (brouillon) → corps puis réponse `AppelOut`
```json
{ "mode": "manuel",
  "statuts": [ { "etudiant_id": "uid123", "statut": "present" } ] }
```
Statuts acceptés dans un brouillon : `present`, `absent`, `a_verifier`, `non_reconnu`.

`POST /api/absences/valider` → corps `ValiderRequest`
```json
{
  "seance_id": "s2", "mode": "visage",
  "statuts": [
    { "etudiant_id": "uid123", "statut": "present", "score": 0.52 },
    { "etudiant_id": "uid456", "statut": "absent", "score": null }
  ]
}
```
- `statuts` doit contenir **exactement** les étudiants du groupe (sinon 422 `appel_incomplet` / `etudiant_hors_groupe`).
- Seuls `present` et `absent` sont acceptés (sinon 422 `statut_non_final`) : le professeur tranche tous les cas `a_verifier` et `non_reconnu`.
- `score` est optionnel (conservé sur l'absence pour la réclamation).

Réponse 200 `ValiderOut`
```json
{ "seance": { "...": "SeanceOut" }, "presents": 22, "absents": 2,
  "absences_creees": 2, "notifications_envoyees": 2 }
```
Séance déjà validée → 409 `seance_deja_validee`.

### 4.5 Création de séance

`SeanceCreate` (POST /api/seances)
```json
{ "module_id": "sit202", "groupe_id": "sit2-g2", "professeur_id": "p3",
  "salle": "Amphi 3",
  "debut": "2026-12-14T14:30:00Z", "fin": "2026-12-14T16:15:00Z" }
```
- `professeur_id` : obligatoire pour un admin, ignoré pour un professeur (utilisé : lui-même).
- Il faut une affectation `(professeur, module, groupe)` (sinon 409 `affectation_inexistante`).
- `fin > debut`, durée ≤ 6 h, même jour métier (sinon 422 `validation_echouee`).
- Chevauchement du professeur ou du groupe → 409 `conflit_horaire`.

### 4.6 Absences et accueil étudiant

`AbsenceOut`
```json
{
  "id": "s2__uid123", "seance_id": "s2",
  "module": "Cryptographie", "professeur": "Pr. K. Benjelloun", "salle": "Salle B12",
  "debut": "2026-12-05T10:30:00Z", "fin": "2026-12-05T12:15:00Z",
  "mode": "visage", "statut": "non_justifiee", "score": 1.18,
  "reclamation_id": null,
  "etudiant": { "id": "uid123", "prenom": "Yasmine", "nom": "El Idrissi", "matricule": "SIT24-001" }
}
```
`etudiant` n'est renvoyé qu'aux rôles `A` et `P`.

`GET /api/me/accueil` → `AccueilEtudiantOut`
```json
{
  "groupe": "SIT2 – G1",
  "assiduite": 0.88, "absences": 6, "seances": 54, "serie": 6,
  "semaine": ["present", "present", "absent", "aujourdhui", "a_venir", "libre"],
  "prochaine_seance": { "...": "SeanceOut ou null" },
  "stats_modules": [
    { "module_id": "sit204", "module": "Conduite de projet", "absences": 3, "seances": 12, "seuil": 4 }
  ],
  "non_lues": 2
}
```
- `assiduite = 1 - absences / seances` (séances validées du groupe).
- `semaine` : 6 entrées, lundi à samedi.
- `serie` : nombre de séances validées consécutives (les plus récentes) sans absence.

### 4.7 Réclamations

`ReclamationCreate` (POST, rôle E)
```json
{ "absence_id": "s2__uid123", "motif": "erreur_reconnaissance",
  "description": "J'étais au deuxième rang.", "justificatif_nom": null }
```
Conditions : l'absence appartient à l'étudiant et est `non_justifiee` (sinon 403 / 409 `absence_non_reclamable`) ; une seule réclamation par absence (409 `reclamation_existante`). Effet : l'absence passe à `en_reclamation`, les admins sont notifiés.

`ReclamationOut`
```json
{
  "id": "s2__uid123", "absence_id": "s2__uid123",
  "etudiant": { "id": "uid123", "prenom": "Yasmine", "nom": "El Idrissi",
                "matricule": "SIT24-001", "groupe": "SIT2 – G1", "avatar_index": 0 },
  "module": "Cryptographie", "date_absence": "2026-12-05T10:30:00Z",
  "motif": "erreur_reconnaissance", "description": "…", "cree_le": "2026-12-06T09:00:00Z",
  "statut": "en_attente", "reponse": null, "justificatif": null,
  "mode": "visage", "distance": 1.18
}
```
`distance` = score IA de l'absence (`null` en appel manuel).

`TraiterRequest` (POST /api/reclamations/{id}/traiter, rôle A)
```json
{ "decision": "acceptee", "reponse": "Certificat valide, absence justifiée." }
```
`reponse` optionnelle (≤ 500 car.). Si `acceptee` → absence `justifiee` ; si `refusee` → absence `non_justifiee`. L'étudiant est notifié. Déjà traitée → 409 `reclamation_deja_traitee`.

### 4.8 Notifications, journal, tableau de bord, paramètres

```json
// NotificationOut
{ "id": "n1", "type": "absence", "titre": "Absence enregistrée",
  "message": "Conduite de projet · validée par Pr. H. Ouali",
  "date": "2026-12-09T12:20:00Z", "lue": false }

// JournalOut
{ "type": "validation", "texte": "Pr. Benjelloun a validé l'appel · Programmation mobile",
  "date": "2026-12-11T09:42:00Z" }

// DashboardOut
{
  "taux_global": 0.88,
  "taux_semaine": [0.93, 0.89, 0.95, 0.86, 0.91, 0.78],
  "etudiants": 312, "professeurs": 24, "seances_semaine": 86,
  "reclamations_en_attente": 3,
  "groupes": [ { "libelle": "SIT2 – G1", "filiere": "Sécurité IT", "effectif": 24, "taux": 0.91 } ],
  "enrolement": [ { "groupe_id": "sit2-g1", "groupe": "SIT2 – G1", "enroles": 21, "total": 24 } ],
  "journal": [ { "type": "validation", "texte": "…", "date": "…" } ]
}

// ParametresOut = ParametresIn (PUT)
{ "seuil_bas": 0.90, "seuil_haut": 1.10,
  "voix_seuil_present": 0.75, "voix_seuil_verifier": 0.55,
  "poids_visage": 0.6, "poids_voix": 0.4, "seuil_absences": 4 }
```
Contraintes : `0.5 ≤ seuil_bas < seuil_haut ≤ 1.5` ; `voix_seuil_verifier < voix_seuil_present` ; `poids_visage + poids_voix = 1`.

## 5. Contrat IA (figé)

Les cinq endpoints existent dès maintenant avec des **implémentations factices** (`backend/app/ia/`). Les 4 personnes IA remplacent les modules sans changer ce contrat (voir `GUIDE_IA.md`).

### 5.1 Enrôlement

`POST /api/enrolement/visage` — `multipart/form-data`, rôle A

| Champ | Type | Règle |
|---|---|---|
| `etudiant_id` | texte | requis |
| `consentement` | texte `true` | requis, sinon 422 `consentement_requis` |
| `photos` | fichier ×1 à 5 | un seul visage par photo (sinon 422 `aucun_visage` / `plusieurs_visages`) |

`POST /api/enrolement/voix` — `multipart/form-data`, rôle A : `etudiant_id`, `consentement`, `audios` (fichier ×1 à 5).

Réponse `EnrolementOut`
```json
{ "etudiant_id": "uid123", "modalite": "visage", "enrole": true,
  "nb_echantillons": 1, "qualite": 0.97 }
```

### 5.2 Reconnaissance

| Route | Champs multipart | Métrique |
|---|---|---|
| `POST /api/reconnaissance` | `seance_id`, `photos` ×1 à 5 | `distance_euclidienne` (plus petit = meilleur) |
| `POST /api/reconnaissance/voix` | `seance_id`, `audios` ×1 à 10 | `similarite_cosinus` (plus grand = meilleur) |
| `POST /api/reconnaissance/combinee` | `seance_id`, `photos` ×1 à 5, `audios` ×1 à 10 | `confiance_fusion` (0 à 1, plus grand = meilleur) |

Réponse `ReconnaissanceOut`
```json
{
  "seance_id": "s2",
  "mode": "visage",
  "metrique": "distance_euclidienne",
  "seuils": { "bas": 0.90, "haut": 1.10 },
  "nb_photos": 3,
  "nb_visages_detectes": 22,
  "resultats": [
    { "etudiant_id": "uid123", "statut": "present",     "score": 0.52 },
    { "etudiant_id": "uid456", "statut": "a_verifier",  "score": 1.02 },
    { "etudiant_id": "uid789", "statut": "non_reconnu", "score": null }
  ]
}
```

Garanties du contrat :
- `resultats` contient **une entrée par étudiant du groupe de la séance**, jamais d'autre étudiant.
- `statut` ∈ `present` \| `a_verifier` \| `non_reconnu`. **Jamais `absent`** : l'IA ne décide pas d'une absence.
- `score` vaut `null` si aucun candidat n'a été trouvé.
- `seuils` : visage = `{bas, haut}` ; voix = `{present, verifier}` ; combinée = `{present, verifier}`.
- `mode` : `visage` \| `voix` \| `combine`.
- Les résultats sont des **propositions** : le professeur les vérifie, puis valide via `POST /api/absences/valider`.

### 5.3 Indisponibilité

Si le moteur est indisponible (modèle non chargé, erreur interne, `IA_FORCE_UNAVAILABLE=true`) :

```
HTTP 503
{ "code": "service_ia_indisponible", "message": "Le service de reconnaissance est indisponible. Utilisez l'appel manuel." }
```
Le mobile affiche l'écran « IA indisponible » et propose l'appel manuel.

## 6. Correspondance avec le mobile

| Modèle Dart | Schéma API |
|---|---|
| `AppUser` | `UtilisateurOut` |
| `Etudiant` | `EtudiantOut` |
| `Seance` | `SeanceOut` |
| `FaceMatch` | `ReconnaissanceOut.resultats[]` + `EtudiantOut` (confiance calculée côté mobile à partir de `score`) |
| `Absence` | `AbsenceOut` |
| `Reclamation` | `ReclamationOut` |
| `AppNotification` | `NotificationOut` |
| `ModuleStat` | `AccueilEtudiantOut.stats_modules[]` |
| `GroupeStat`, `JournalEntry`, `DashboardStats` | `DashboardOut` |
| `ModuleInfo` | `ModuleOut` |
| `Affectation` | `AffectationOut` |
| `Seuils` | `ParametresOut` |
