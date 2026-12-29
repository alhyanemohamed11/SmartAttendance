
# Contrat API — SmartAttendance

Backend FastAPI.

Préfixe : /api

Documentation interactive :

- /docs
- /openapi.json

Modèle de données : CONTRAT_FIRESTORE.md.

Contrat des modules IA : CONTRAT_IA.md.

## 1. Conventions générales

| Sujet | Règle |
|---|---|
| Authentification | Firebase ID Token |
| En-tête | Authorization: Bearer TOKEN |
| Rôles | Admin, Professeur, Étudiant |
| Format | JSON UTF-8 |
| Nommage | snake_case |
| Dates | ISO 8601 UTC |
| Pagination | limit et offset |
| Limit par défaut | 100 |
| Limit maximum | 500 |
| Offset par défaut | 0 |
| Connexion | 15 secondes |
| Traitement IA | 30 secondes initialement, à ajuster après mesure |
| Médias | multipart/form-data |
| Embeddings | Jamais retournés au client |

Toutes les routes sont protégées sauf GET /health.

Les jetons sont vérifiés avec Firebase Admin SDK.

Le profil utilisateur est chargé depuis utilisateurs/{uid}.

### 1.1 Rôles

- A : administrateur.
- P : professeur.
- E : étudiant.

### 1.2 Format des erreurs

```json
{
  "code": "seance_deja_validee",
  "message": "L'appel de cette séance est déjà validé."
}
```

Toutes les erreurs doivent respecter ce format.

| HTTP | Code |
|---|---|
| 400 | requete_invalide |
| 401 | non_authentifie |
| 401 | token_invalide |
| 401 | token_expire |
| 403 | compte_desactive |
| 403 | profil_introuvable |
| 403 | acces_refuse |
| 404 | introuvable |
| 409 | conflit |
| 409 | email_existant |
| 409 | matricule_existant |
| 409 | code_existant |
| 409 | affectation_existante |
| 409 | affectation_inexistante |
| 409 | conflit_horaire |
| 409 | seance_deja_validee |
| 409 | reclamation_existante |
| 409 | reclamation_deja_traitee |
| 409 | absence_non_reclamable |
| 409 | ressource_referencee |
| 413 | fichier_trop_volumineux |
| 415 | type_media_invalide |
| 422 | validation_echouee |
| 422 | appel_incomplet |
| 422 | statut_non_final |
| 422 | etudiant_hors_groupe |
| 422 | consentement_requis |
| 422 | aucun_visage |
| 422 | plusieurs_visages |
| 422 | audio_invalide |
| 422 | video_invalide |
| 500 | erreur_interne |
| 503 | service_ia_indisponible |

Les détails internes des erreurs 500 restent dans les logs.

## 2. Règles métier

1. L'IA propose les présences.
2. Le professeur valide définitivement l'appel.
3. L'IA ne valide jamais automatiquement une absence.
4. L'appel manuel reste disponible.
5. Un professeur accède uniquement à ses séances.
6. Un étudiant accède uniquement à ses propres données.
7. Les embeddings ne sont jamais retournés au client.
8. Les actions sensibles sont journalisées.
9. Les médias biométriques ne sont pas conservés durablement.

## 3. Routes

### 3.1 Session

| Méthode | Chemin | Rôles | Description |
|---|---|---|---|
| GET | /health | Public | Disponibilité |
| POST | /api/session | A P E | Ouverture de session |
| GET | /api/me | A P E | Profil courant |

### 3.2 Utilisateurs

| Méthode | Chemin | Rôles | Description |
|---|---|---|---|
| GET | /api/utilisateurs | A | Liste |
| POST | /api/utilisateurs | A | Création |
| GET | /api/utilisateurs/{id} | A | Détail |
| PATCH | /api/utilisateurs/{id} | A | Modification |
| DELETE | /api/utilisateurs/{id} | A | Désactivation |
| DELETE | /api/utilisateurs/{id}/definitif | A | Effacement irréversible avec `?confirmer=true`. Refus si compte courant ou dossier scolaire lié. 204 si terminé, 503 si résultat incertain. Actualiser puis réessayer si le compte reste présent. |
| GET | /api/etudiants | A P | Liste des étudiants |

Filtres utilisateurs :

- role
- q
- groupe_id
- actif

Filtres étudiants :

- groupe_id
- q
- enrole

Le professeur accède uniquement aux étudiants
de ses groupes.

### 3.3 Référentiel

| Méthode | Chemin | Rôles | Description |
|---|---|---|---|
| GET | /api/filieres | A P E | Liste |
| POST | /api/filieres | A | Création |
| PATCH / DELETE | /api/filieres/{id} | A | Gestion |
| GET | /api/groupes | A P E | Liste |
| POST | /api/groupes | A | Création |
| PATCH / DELETE | /api/groupes/{id} | A | Gestion |
| GET | /api/modules | A P E | Liste |
| POST | /api/modules | A | Création |
| PATCH / DELETE | /api/modules/{id} | A | Gestion |
| GET | /api/affectations | A P | Liste |
| POST | /api/affectations | A | Création |
| DELETE | /api/affectations/{id} | A | Suppression |

Filtres :

- Groupes : filiere_id.
- Modules : filiere_id.
- Affectations : professeur_id, groupe_id.

Les codes sont uniques et immuables.

La suppression d'une ressource référencée est refusée.

### 3.4 Séances et appel

| Méthode | Chemin | Rôles | Description |
|---|---|---|---|
| GET | /api/seances | A P E | Liste |
| POST | /api/seances | A P | Création |
| GET | /api/seances/{id} | A P E | Détail |
| PATCH | /api/seances/{id} | A P | Modification |
| DELETE | /api/seances/{id} | A P | Suppression |
| GET | /api/seances/{id}/appel | P | Liste d'appel |
| PUT | /api/seances/{id}/appel | P | Brouillon |
| POST | /api/absences/valider | P | Validation |

Filtres séances :

- date
- du
- au
- statut
- professeur_id
- groupe_id

Le professeur accède à ses séances.

L'étudiant accède aux séances de son groupe.

Une séance validée ne peut plus être modifiée.
Sa suppression exige le rôle administrateur et une confirmation explicite
via `DELETE /api/seances/{id}?confirmer_validee=true`. Sans confirmation,
le serveur conserve la réponse 409 pour une séance validée. Le paramètre
est réservé aux séances validées. Une réclamation liée ou plus de 498
absences et notifications cumulées bloquent la suppression (409).
Une transaction efface la séance, ses absences et ses notifications
référencées par `ref.seance_id`, puis consigne la suppression dans le journal.

### 3.5 Absences

| Méthode | Chemin | Rôles |
|---|---|---|
| GET | /api/absences | A P E |
| GET | /api/absences/{id} | A P E |
| GET | /api/me/accueil | E |

Filtres absences :

- seance_id
- etudiant_id
- statut

### 3.6 Réclamations

| Méthode | Chemin | Rôles |
|---|---|---|
| POST | /api/reclamations | E |
| GET | /api/reclamations | A P E |
| GET | /api/reclamations/{id} | A P E |
| POST | /api/reclamations/{id}/traiter | A |

Filtre : statut.

Le professeur possède un accès en lecture seule
aux réclamations concernant ses séances.

### 3.7 Notifications et administration

| Méthode | Chemin | Rôles |
|---|---|---|
| GET | /api/notifications | A P E |
| POST | /api/notifications/{id}/lire | A P E |
| POST | /api/notifications/lire-tout | A P E |
| GET | /api/admin/dashboard | A |
| GET | /api/admin/journaux | A |
| GET | /api/parametres | A P |
| PUT | /api/parametres | A |

Filtres :

- Notifications : non_lues.
- Journaux : type.

### 3.8 Intelligence artificielle

| Méthode | Chemin | Rôles | Sortie |
|---|---|---|---|
| POST | /api/enrolement/visage | A | EnrolementOut |
| POST | /api/enrolement/voix | A | EnrolementOut |
| DELETE | /api/enrolement/voix/{etudiant_id} | A | 204, empreinte supprimée |
| POST | /api/reconnaissance | P | ReconnaissanceOut |
| POST | /api/reconnaissance/voix | P | ReconnaissanceOut |
| POST | /api/reconnaissance/voix/segment | P | ReconnaissanceSegmentOut |
| POST | /api/reconnaissance/combinee | P | ReconnaissanceOut |

## 4. Schémas JSON

### 4.1 UtilisateurOut

```json
{
  "id": "uid123",
  "email": "y.elidrissi@fstg.ac.ma",
  "prenom": "Yasmine",
  "nom": "El Idrissi",
  "role": "etudiant",
  "actif": true,
  "detail": "SIT2 - G1",
  "departement": null,
  "avatar_index": 0,
  "groupe_id": "sit2-g1",
  "matricule": "SIT24-001",
  "enrole_visage": true,
  "enrole_voix": false
}
```

Les champs groupe_id, matricule et enrole_* valent null
pour les utilisateurs qui ne sont pas étudiants.

### 4.2 UtilisateurCreate

```json
{
  "email": "prenom.nom@fstg.ac.ma",
  "prenom": "Prenom",
  "nom": "Nom",
  "role": "etudiant",
  "mot_de_passe_initial": "MotDePasseTest",
  "matricule": "SIT24-002",
  "groupe_id": "sit2-g1",
  "actif": true
}
```

Le département est obligatoire pour les professeurs
et les administrateurs.

Le matricule et le groupe sont obligatoires
pour les étudiants.

Le mot de passe initial est facultatif.

S'il est fourni, il doit contenir au moins huit caractères.

Si le serveur génère le mot de passe, la réponse 201
contient mot_de_passe_temporaire.

Ce mot de passe est affiché une seule fois.

### 4.3 UtilisateurUpdate

Champs modifiables :

- prenom
- nom
- actif
- departement
- groupe_id
- matricule

L'email n'est pas modifiable.

### 4.4 EtudiantOut

```json
{
  "id": "uid123",
  "prenom": "Yasmine",
  "nom": "El Idrissi",
  "matricule": "SIT24-001",
  "groupe_id": "sit2-g1",
  "groupe": "SIT2 - G1",
  "avatar_index": 0,
  "enrole_visage": true,
  "enrole_voix": false
}
```

### 4.5 FiliereOut

```json
{
  "id": "sit",
  "code": "SIT",
  "libelle": "Securite IT"
}
```

FiliereCreate :

- code
- libelle

### 4.6 GroupeOut

```json
{
  "id": "sit2-g1",
  "code": "SIT2-G1",
  "libelle": "SIT2 - G1",
  "filiere_id": "sit",
  "filiere": "Securite IT",
  "annee_universitaire": "2026/2027",
  "effectif": 24
}
```

GroupeCreate :

- code
- libelle
- filiere_id
- annee_universitaire

### 4.7 ModuleOut

```json
{
  "id": "sit201",
  "code": "SIT201",
  "libelle": "Cryptographie",
  "filiere_id": "sit",
  "filiere": "Securite IT",
  "heures": 42
}
```

ModuleCreate :

- code
- libelle
- filiere_id
- heures

### 4.8 AffectationOut

```json
{
  "id": "p1__sit201__sit2-g1",
  "professeur_id": "p1",
  "professeur": "Pr. Benjelloun",
  "module_id": "sit201",
  "module": "Cryptographie",
  "groupe_id": "sit2-g1",
  "groupe": "SIT2 - G1"
}
```

AffectationCreate :

- professeur_id
- module_id
- groupe_id

### 4.9 SeanceOut

```json
{
  "id": "s1",
  "module_id": "sit203",
  "module": "Programmation mobile",
  "groupe_id": "sit2-g1",
  "groupe": "SIT2 - G1",
  "professeur_id": "p1",
  "professeur": "Pr. Benjelloun",
  "salle": "Salle B12",
  "debut": "2026-12-11T08:30:00Z",
  "fin": "2026-12-11T10:15:00Z",
  "effectif": 24,
  "presents": 22,
  "mode": "manuel",
  "validee": true
}
```

Les champs presents et mode valent null
tant que la séance n'est pas validée.

### 4.10 SeanceCreate

```json
{
  "module_id": "sit203",
  "groupe_id": "sit2-g1",
  "professeur_id": "p1",
  "salle": "Salle B12",
  "debut": "2026-12-11T08:30:00Z",
  "fin": "2026-12-11T10:15:00Z"
}
```

Règles :

- professeur_id obligatoire pour l'administrateur.
- Pour un professeur, utiliser son propre identifiant.
- Affectation valide obligatoire.
- Heure de fin supérieure à l'heure de début.
- Durée maximale de six heures.
- Même jour métier.
- Aucun conflit horaire.

### 4.11 AppelOut

GET /api/seances/{id}/appel

```json
{
  "seance": {
    "...": "SeanceOut"
  },
  "mode": "visage",
  "etudiants": [
    {
      "id": "uid123",
      "prenom": "Yasmine",
      "nom": "El Idrissi",
      "matricule": "SIT24-001",
      "avatar_index": 0,
      "enrole_visage": true,
      "enrole_voix": false,
      "statut": "absent"
    }
  ]
}
```

Sans brouillon, l'appel manuel utilise absent par défaut.

Les propositions IA utilisent leurs propres statuts.

### 4.12 Brouillon d'appel

PUT /api/seances/{id}/appel

```json
{
  "mode": "visage",
  "statuts": [
    {
      "etudiant_id": "uid123",
      "statut": "present"
    },
    {
      "etudiant_id": "uid456",
      "statut": "a_verifier"
    }
  ]
}
```

Statuts autorisés :

- present
- absent
- a_verifier
- non_reconnu

Le brouillon doit être fusionné avec les données existantes.

### 4.13 ValiderRequest

POST /api/absences/valider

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

Règles :

- Tous les étudiants actifs du groupe doivent être inclus.
- Aucun étudiant extérieur au groupe.
- Aucun doublon.
- Seuls present et absent sont acceptés.
- Le score est facultatif.
- Le professeur tranche les statuts incertains.

### 4.14 ValiderOut

```json
{
  "seance": {
    "...": "SeanceOut"
  },
  "presents": 22,
  "absents": 2,
  "absences_creees": 2,
  "notifications_envoyees": 2
}
```

### 4.15 AbsenceOut

```json
{
  "id": "s2__uid123",
  "seance_id": "s2",
  "module": "Cryptographie",
  "professeur": "Pr. Benjelloun",
  "salle": "Salle B12",
  "debut": "2026-12-05T10:30:00Z",
  "fin": "2026-12-05T12:15:00Z",
  "mode": "visage",
  "statut": "non_justifiee",
  "score": 1.18,
  "reclamation_id": null,
  "etudiant": {
    "id": "uid123",
    "prenom": "Yasmine",
    "nom": "El Idrissi",
    "matricule": "SIT24-001"
  }
}
```

Le bloc etudiant est retourné uniquement
aux administrateurs et professeurs autorisés.

### 4.16 AccueilEtudiantOut

```json
{
  "groupe": "SIT2 - G1",
  "assiduite": 0.88,
  "absences": 6,
  "seances": 54,
  "serie": 6,
  "semaine": [
    "present",
    "present",
    "absent",
    "aujourdhui",
    "a_venir",
    "libre"
  ],
  "prochaine_seance": null,
  "stats_modules": [
    {
      "module_id": "sit204",
      "module": "Conduite de projet",
      "absences": 3,
      "seances": 12,
      "seuil": 4
    }
  ],
  "non_lues": 2
}
```

La semaine contient six entrées, du lundi au samedi.

La série représente les séances validées consécutives
sans absence selon les règles métier.

### 4.17 ReclamationCreate

```json
{
  "absence_id": "s2__uid123",
  "motif": "erreur_reconnaissance",
  "description": "J'etais present.",
  "justificatif_nom": null
}
```

Conditions :

- L'absence appartient à l'étudiant.
- L'absence est non_justifiee.
- Une seule réclamation par absence.

### 4.18 ReclamationOut

```json
{
  "id": "s2__uid123",
  "absence_id": "s2__uid123",
  "etudiant": {
    "id": "uid123",
    "prenom": "Yasmine",
    "nom": "El Idrissi",
    "matricule": "SIT24-001",
    "groupe": "SIT2 - G1",
    "avatar_index": 0
  },
  "module": "Cryptographie",
  "date_absence": "2026-12-05T10:30:00Z",
  "motif": "erreur_reconnaissance",
  "description": "J'etais present.",
  "cree_le": "2026-12-06T09:00:00Z",
  "statut": "en_attente",
  "reponse": null,
  "justificatif": null,
  "mode": "visage",
  "distance": 1.18
}
```

### 4.19 TraiterRequest

```json
{
  "decision": "acceptee",
  "reponse": "Absence justifiee."
}
```

Décisions :

- acceptee
- refusee

La réponse est facultative, maximum 500 caractères.

### 4.20 NotificationOut

```json
{
  "id": "n1",
  "type": "absence",
  "titre": "Absence enregistree",
  "message": "Cryptographie",
  "date": "2026-12-09T12:20:00Z",
  "lue": false
}
```

### 4.21 JournalOut

```json
{
  "type": "validation",
  "texte": "Le professeur a valide l'appel.",
  "date": "2026-12-11T09:42:00Z"
}
```

### 4.22 DashboardOut

```json
{
  "taux_global": 0.88,
  "taux_semaine": [
    0.93,
    0.89,
    0.95,
    0.86,
    0.91,
    0.78
  ],
  "etudiants": 312,
  "professeurs": 24,
  "seances_semaine": 86,
  "reclamations_en_attente": 3,
  "groupes": [
    {
      "libelle": "SIT2 - G1",
      "filiere": "Securite IT",
      "effectif": 24,
      "taux": 0.91
    }
  ],
  "enrolement": [
    {
      "groupe_id": "sit2-g1",
      "groupe": "SIT2 - G1",
      "enroles": 21,
      "total": 24
    }
  ],
  "journal": [
    {
      "type": "validation",
      "texte": "Appel valide",
      "date": "2026-12-11T09:42:00Z"
    }
  ]
}
```

### 4.23 ParametresOut / ParametresIn

```json
{
  "seuil_bas": 0.90,
  "seuil_haut": 1.10,
  "voix_seuil_present": 0.75,
  "voix_seuil_verifier": 0.55,
  "poids_visage": 0.6,
  "poids_voix": 0.4,
  "seuil_absences": 4
}
```

Contraintes :

- 0.5 <= seuil_bas < seuil_haut <= 1.5.
- voix_seuil_verifier < voix_seuil_present.
- poids_visage + poids_voix = 1.

## 5. Contrat IA

Les endpoints IA doivent respecter les schémas communs.

Tant que les moteurs réels ne sont pas disponibles,
les services peuvent retourner HTTP 503.

### 5.1 Enrôlement facial

POST /api/enrolement/visage

Rôle : A.

Content-Type : multipart/form-data.

| Champ | Type | Contrainte |
|---|---|---|
| etudiant_id | Texte | Obligatoire |
| consentement | Texte | true |
| photos | Fichiers | 1 à 5 photos |

Contraintes :

- JPEG ou PNG.
- 8 Mo maximum par photo.
- Exactement un visage par photo.
- Consentement biométrique obligatoire.

Les photos sont utilisées pour générer
l'embedding de référence.

### 5.2 Enrôlement vocal

POST /api/enrolement/voix

Rôle : A.

| Champ | Type | Contrainte |
|---|---|---|
| etudiant_id | Texte | Obligatoire |
| consentement | Texte | true |
| audios | Fichiers | 1 à 5 |

Formats :

- WAV
- M4A
- MP3
- OGG
- AAC

Taille maximale : 10 Mo par fichier.

Révocation : `DELETE /api/enrolement/voix/{etudiant_id}` (rôle A).
Supprime l'empreinte de `empreintes_voix` et retourne HTTP 204.

### 5.3 EnrolementOut

```json
{
  "etudiant_id": "uid123",
  "modalite": "visage",
  "enrole": true,
  "nb_echantillons": 3,
  "qualite": 0.97
}
```

Modalités :

- visage
- voix

### 5.4 Reconnaissance faciale par vidéo

POST /api/reconnaissance

Rôle : P.

Content-Type : multipart/form-data.

| Champ | Type | Contrainte |
|---|---|---|
| seance_id | Texte | Obligatoire |
| video | Fichier | Une vidéo MP4 |

Contraintes vidéo :

- Format MP4.
- Durée maximale : 15 secondes.
- Taille maximale : 30 Mo.
- Résolution cible : 720p.
- Audio désactivé en mode facial.
- Une seule vidéo par requête.

Le serveur doit vérifier le contenu réel du fichier.

Une extension MP4 seule ne suffit pas à prouver
que la vidéo est valide.

### 5.5 Traitement vidéo

Le backend :

1. Vérifie l'authentification.
2. Vérifie le rôle professeur.
3. Vérifie les droits sur la séance.
4. Vérifie que la séance n'est pas validée.
5. Vérifie le média reçu.
6. Transmet la vidéo au module IA.
7. Extrait les frames avec OpenCV.
8. Détecte les visages avec MTCNN.
9. Génère les embeddings avec FaceNet.
10. Compare les embeddings aux références.
11. Fusionne les observations multi-frames.
12. Retourne les propositions.

Paramètres initiaux :

- Une frame par seconde.
- Maximum 15 frames.
- Extraction réalisée côté serveur.

### 5.6 Reconnaissance vocale

POST /api/reconnaissance/voix

Rôle : P.

| Champ | Type | Contrainte |
|---|---|---|
| seance_id | Texte | Obligatoire |
| audios | Fichiers | 1 à 10 |

Métrique : similarite_cosinus.

### 5.6.1 Segment vocal continu

POST /api/reconnaissance/voix/segment

Rôle : P, uniquement le professeur propriétaire de la séance.

| Champ multipart | Type | Contrainte |
|---|---|---|
| seance_id | Texte | Obligatoire |
| etudiant_attendu_id | Texte | Étudiant de la séance |
| etudiants_reconnus | Textes répétés | IDs déjà reconnus, tous du groupe |
| audio | Fichier | Un WAV mono PCM 16 kHz, 10 Mo maximum |

Durée audio maximale : 30 secondes. La parole utile doit durer au moins
1,5 seconde. Un segment sans parole exploitable renvoie `resultats: []` et
ne modifie aucun statut. Le serveur compare d'abord l'étudiant attendu,
puis les étudiants du groupe qui ne figurent pas dans `etudiants_reconnus`.
La réponse ne contient que les correspondances présentes ou à vérifier.
Une ambiguïté renvoie les candidats concernés avec `a_verifier`.

Exemple de réponse sans correspondance :

```json
{
  "seance_id": "s2",
  "mode": "voix",
  "metrique": "similarite_cosinus",
  "seuils": {"present": 0.75, "verifier": 0.55},
  "resultats": []
}
```

Cette route est sans écriture : elle ne sauvegarde pas l'audio, le brouillon
ou une absence. Seul `POST /api/absences/valider` enregistre les absences,
après confirmation du professeur.

### 5.7 Reconnaissance combinée

POST /api/reconnaissance/combinee

Rôle : P.

| Champ | Type | Contrainte |
|---|---|---|
| seance_id | Texte | Obligatoire |
| video | Fichier | Une vidéo MP4 |
| audios | Fichiers | 1 à 10 |

La vidéo respecte les contraintes du mode facial.

Les audios respectent les contraintes du mode vocal.

Métrique : confiance_fusion.

### 5.8 ReconnaissanceOut

```json
{
  "seance_id": "s2",
  "mode": "visage",
  "metrique": "distance_euclidienne",
  "seuils": {
    "bas": 0.90,
    "haut": 1.10
  },
  "nb_photos": 10,
  "nb_visages_detectes": 42,
  "resultats": [
    {
      "etudiant_id": "uid123",
      "statut": "present",
      "score": 0.52
    },
    {
      "etudiant_id": "uid456",
      "statut": "a_verifier",
      "score": 1.02
    },
    {
      "etudiant_id": "uid789",
      "statut": "non_reconnu",
      "score": null
    }
  ]
}
```

Le champ nb_photos est conservé pour la compatibilité
avec les modèles existants.

Pour une reconnaissance vidéo, il représente
le nombre de frames analysées.

Pour le mode vocal seul, il vaut 0.

nb_visages_detectes représente le nombre total
d'observations faciales détectées.

Ce nombre peut être supérieur au nombre d'étudiants,
car un même étudiant peut apparaître dans plusieurs frames.

### 5.9 Statuts IA

| Statut | Signification |
|---|---|
| present | Présence proposée |
| a_verifier | Reconnaissance incertaine |
| non_reconnu | Identité non confirmée |

Le statut absent ne doit jamais être produit
automatiquement par le moteur IA.

### 5.10 Métriques

| Mode | Métrique | Interprétation |
|---|---|---|
| visage | distance_euclidienne | Plus petit = meilleur |
| voix | similarite_cosinus | Plus grand = meilleur |
| combine | confiance_fusion | Plus grand = meilleur |

Pour le visage :

- Distance <= seuil_bas : present.
- Distance > seuil_bas et <= seuil_haut : a_verifier.
- Distance > seuil_haut : non_reconnu.

Pour la voix :

- Similarité >= voix_seuil_present : present.
- Similarité >= voix_seuil_verifier mais inférieure
  au seuil de présence : a_verifier.
- Similarité inférieure au seuil de vérification :
  non_reconnu.

Les seuils sont calibrés à partir des tests.

### 5.11 Garanties

- Une seule proposition par étudiant du groupe.
- Aucun étudiant extérieur au groupe dans les résultats.
- Aucun doublon.
- Aucun embedding retourné.
- Fusion des observations multi-frames.
- Aucun étudiant déclaré absent automatiquement.
- Validation finale obligatoire par le professeur.

### 5.12 Exemple de requête vidéo

```bash
curl -X POST http://localhost:8000/api/reconnaissance \
  -H "Authorization: Bearer FIREBASE_ID_TOKEN" \
  -F "seance_id=s2" \
  -F "video=@classe.mp4;type=video/mp4"
```

Sous Windows, utiliser curl.exe et adapter
la syntaxe de continuation des lignes au terminal.

### 5.13 Gestion des erreurs IA

| Situation | HTTP | Code |
|---|---|---|
| Vidéo trop volumineuse | 413 | fichier_trop_volumineux |
| Format non autorisé | 415 | type_media_invalide |
| Vidéo corrompue | 422 | video_invalide |
| Durée excessive | 422 | video_invalide |
| Consentement absent | 422 | consentement_requis |
| Aucun visage en enrôlement | 422 | aucun_visage |
| Plusieurs visages en enrôlement | 422 | plusieurs_visages |
| Audio invalide | 422 | audio_invalide |
| Moteur indisponible | 503 | service_ia_indisponible |

Une vidéo valide sans visage exploitable doit produire
des propositions non_reconnu plutôt que des absences.

En cas d'indisponibilité du moteur,
le mobile propose l'appel manuel.

## 6. Gestion des médias

Les photos, vidéos, frames et audios sont utilisés
uniquement pour le traitement nécessaire.

Ils ne doivent pas être conservés durablement.

Les fichiers temporaires nécessaires au décodage
doivent être supprimés après utilisation.

Le nettoyage doit également être effectué en cas d'erreur.

Firestore conserve les références biométriques autorisées,
pas les vidéos ni les frames.

## 7. Sécurité

- Vérification des jetons Firebase.
- Contrôle des rôles.
- Contrôle de propriété des ressources.
- Validation des tailles et contenus.
- Limitation des traitements vidéo.
- Protection des références biométriques.
- Consentement obligatoire.
- HTTPS pour les données réelles.
- Journalisation sans exposition des données sensibles.

## 8. Compatibilité

L'enrôlement facial conserve le champ photos.

Les endpoints de reconnaissance faciale et combinée
utilisent désormais le champ video.

Le champ photos n'est plus utilisé pour l'appel facial.

Le schéma ReconnaissanceOut conserve nb_photos
pour éviter une rupture inutile des modèles existants.

Les routes métier et les collections Firestore
ne nécessitent pas de changement lié à la vidéo.

## 9. Tests de conformité

Les tests backend doivent vérifier :

- L'existence des routes.
- Les rôles autorisés.
- Les schémas de réponse.
- Le format des erreurs.
- Les contrôles métier.
- Les fichiers multipart.
- Les limites vidéo.
- Les statuts IA.
- L'absence d'embeddings dans les réponses.
- La validation définitive.
- Le fonctionnement indépendant de l'appel manuel.

## 10. Évolution du contrat

Toute modification doit être validée par l'équipe.

Les changements doivent être synchronisés entre :

- Flutter.
- FastAPI.
- Les modules IA.
- Les tests.
- La documentation.

Ce contrat décrit le comportement cible.

L'implémentation vidéo et les modules IA doivent être
préparés, développés et testés avant validation finale.
