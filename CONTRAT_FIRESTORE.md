# Contrat Firestore – SmartAttendance

Référence unique du modèle de données. Le backend FastAPI est le **seul** client
de Firestore (Firebase Admin SDK). Le mobile n'utilise ni `cloud_firestore` ni
aucun accès direct : tout passe par l'API (voir `CONTRAT_API.md`).

> Écart assumé avec le cahier des charges : pas de SQLAlchemy/Alembic (la base
> est Firestore) et **aucun `mot_de_passe_hash`** (les identifiants sont gérés
> par Firebase Authentication).

## 1. Conventions

| Sujet | Règle |
|---|---|
| Noms de champs | `snake_case`, en français (identiques dans l'API JSON) |
| Dates | `Timestamp` Firestore (UTC). L'API les sérialise en ISO 8601 (`2026-12-11T08:30:00Z`) |
| Fuseau métier | `Africa/Casablanca` (variable `APP_TIMEZONE`), utilisé pour « le jour » d'une séance |
| Énumérations | chaînes `snake_case` minuscules, sans accent (voir tableau §6) |
| Clés d'identité | `utilisateurs/{uid}` utilise l'UID Firebase Auth ; `etudiants/{uid}` et `professeurs/{uid}` réutilisent le même UID |
| Mot de passe | jamais stocké (ni clair, ni haché) : Firebase Authentication uniquement |
| Embeddings | champs marqués **SERVEUR UNIQUEMENT** : jamais dans un schéma de réponse, jamais dans un log |

## 2. Collections

Types : `str`, `int`, `float`, `bool`, `ts` (Timestamp), `map`, `list`. Le suffixe `?` signifie « peut être `null` ».

### 2.1 `utilisateurs/{uid}`
| Champ | Type | Remarque |
|---|---|---|
| `email` | str | minuscules, unique (garanti par Firebase Auth) |
| `prenom`, `nom` | str | |
| `role` | str | `admin` \| `professeur` \| `etudiant` (source de vérité ; copié aussi en *custom claim* `role`) |
| `actif` | bool | `false` = compte désactivé (désactivé aussi dans Firebase Auth) |
| `departement` | str? | professeur / admin (ex. « Département Informatique », « Service de scolarité ») |
| `avatar_index` | int | 0–7, couleur de l'avatar |
| `cree_le`, `maj_le` | ts | |
| `cree_par` | str? | UID de l'admin créateur |

### 2.2 `filieres/{code_slug}`
ID **déterministe** = slug du code (`sit`). Garantit l'unicité du code.
| Champ | Type | Remarque |
|---|---|---|
| `code` | str | immuable (ex. `SIT`) |
| `libelle` | str | ex. « Sécurité IT » |
| `cree_le` | ts | |

### 2.3 `groupes/{code_slug}`
ID déterministe = slug du code (`sit2-g1`).
| Champ | Type | Remarque |
|---|---|---|
| `code` | str | immuable (ex. `SIT2-G1`) |
| `libelle` | str | affichage (ex. « SIT2 – G1 ») |
| `filiere_id` | str | → `filieres` |
| `annee_universitaire` | str | ex. `2026/2027` |
| `cree_le` | ts | |

### 2.4 `modules/{code_slug}`
ID déterministe = slug du code (`sit201`).
| Champ | Type | Remarque |
|---|---|---|
| `code` | str | immuable (ex. `SIT201`) |
| `libelle` | str | ex. « Cryptographie » |
| `filiere_id` | str | → `filieres` |
| `heures` | int | volume horaire |
| `cree_le` | ts | |

### 2.5 `etudiants/{uid}`
| Champ | Type | Remarque |
|---|---|---|
| `utilisateur_id` | str | = ID du document |
| `matricule` | str | unique (vérifié en transaction), ex. `SIT24-001` |
| `groupe_id` | str | → `groupes` |
| `consentement_biometrique` | bool | requis `true` avant tout enrôlement |
| `consentement_le` | ts? | |
| `enrole_visage` | bool | |
| `enrole_visage_le` | ts? | |
| `embedding_visage` | list<float>? | 512 valeurs (FaceNet). **SERVEUR UNIQUEMENT** |
| `cree_le` | ts | |

### 2.6 `empreintes_voix/{etudiant_id}`
| Champ | Type | Remarque |
|---|---|---|
| `etudiant_id` | str | = ID du document |
| `embedding` | list<float> | 192 valeurs (ECAPA-TDNN). **SERVEUR UNIQUEMENT** |
| `modele` | str | ex. `speechbrain/spkrec-ecapa-voxceleb` |
| `nb_echantillons` | int | |
| `cree_le`, `maj_le` | ts | |

### 2.7 `professeurs/{uid}`
| Champ | Type | Remarque |
|---|---|---|
| `utilisateur_id` | str | = ID du document |
| `departement` | str | miroir de `utilisateurs.departement` (synchronisé par le service) |
| `cree_le` | ts | |

### 2.8 `affectations/{professeur_id}__{module_id}__{groupe_id}`
ID **déterministe** : une même affectation ne peut pas exister deux fois.
| Champ | Type |
|---|---|
| `professeur_id`, `module_id`, `groupe_id` | str |
| `cree_le` | ts |

### 2.9 `seances/{seance_id}` (ID auto)
| Champ | Type | Remarque |
|---|---|---|
| `module_id`, `groupe_id`, `professeur_id` | str | |
| `module_libelle`, `groupe_libelle`, `professeur_nom` | str | dénormalisés à la création |
| `salle` | str | |
| `debut`, `fin` | ts | `fin > debut`, même jour métier |
| `effectif` | int | nb d'étudiants du groupe (recalculé à la validation) |
| `statut` | str | `planifiee` \| `validee` |
| `mode` | str? | `manuel` \| `visage` \| `voix` \| `combine` (renseigné à la validation) |
| `presents` | int? | renseigné à la validation |
| `brouillon` | map? | `{etudiant_id: statut}` : appel en cours (statuts `present`, `absent`, `a_verifier`, `non_reconnu`) |
| `validee_le`, `validee_par` | ts?, str? | |
| `cree_le`, `cree_par` | ts, str | |

Une séance `validee` est **immuable** (toute modification → 409).

### 2.10 `absences/{seance_id}__{etudiant_id}`
ID **déterministe** : **unicité d'une absence par étudiant et par séance**
(une double validation ne peut pas créer de doublon). Seules les absences sont
stockées ; les présences se déduisent (`effectif - absences`).
| Champ | Type | Remarque |
|---|---|---|
| `seance_id`, `etudiant_id` | str | |
| `module_id`, `groupe_id`, `professeur_id` | str | |
| `module_libelle`, `professeur_nom`, `salle` | str | dénormalisés |
| `debut`, `fin` | ts | copiés de la séance |
| `mode` | str | mode d'appel de la séance |
| `statut` | str | `non_justifiee` \| `en_reclamation` \| `justifiee` |
| `score` | float? | distance (visage) ou similarité (voix) ; `null` en manuel |
| `valide_par` | str | UID du professeur |
| `cree_le`, `maj_le` | ts | |

### 2.11 `reclamations/{absence_id}`
ID = ID de l'absence → **une seule réclamation par absence**.
| Champ | Type | Remarque |
|---|---|---|
| `absence_id`, `etudiant_id`, `seance_id` | str | |
| `module_libelle` | str | |
| `date_absence` | ts | |
| `mode` | str | |
| `score` | float? | |
| `motif` | str | `maladie` \| `erreur_reconnaissance` \| `retard_justifie` \| `autre` |
| `description` | str | 5 à 1000 caractères |
| `justificatif_nom` | str? | nom seul (pas d'upload dans cette version) |
| `statut` | str | `en_attente` \| `acceptee` \| `refusee` |
| `reponse` | str? | |
| `traitee_par` | str? | UID de l'admin |
| `traitee_le` | ts? | |
| `cree_le` | ts | |

### 2.12 `notifications/{notification_id}` (ID auto)
| Champ | Type | Remarque |
|---|---|---|
| `utilisateur_id` | str | destinataire |
| `type` | str | `absence` \| `reclamation` \| `rappel` \| `systeme` |
| `titre`, `message` | str | |
| `lue` | bool | |
| `ref` | map? | `{absence_id?, reclamation_id?, seance_id?}` |
| `cree_le` | ts | |

### 2.13 `journaux/{journal_id}` (ID auto)
| Champ | Type | Remarque |
|---|---|---|
| `type` | str | `validation` \| `enrolement` \| `compte` \| `reclamation` (affichage du tableau de bord) |
| `action` | str | code précis, ex. `appel.valide`, `compte.cree`, `compte.desactive`, `referentiel.module.cree`, `parametres.maj`, `session.ouverte`, `reclamation.traitee`, `enrolement.visage` |
| `acteur_id`, `acteur_role` | str | |
| `texte` | str | phrase lisible (ex. « Pr. Benjelloun a validé l'appel · Programmation mobile ») |
| `details` | map? | identifiants concernés (jamais de donnée biométrique) |
| `cree_le` | ts | |

Les actions de référentiel, de paramètres et de session sont rangées sous le type `compte` pour l'affichage.

### 2.14 `parametres/application` (document unique, ajout au §9)
| Champ | Type | Défaut |
|---|---|---|
| `seuil_bas` | float | 0.90 (distance ≤ → `present`) |
| `seuil_haut` | float | 1.10 (distance ≤ → `a_verifier`, au-delà `non_reconnu`) |
| `voix_seuil_present` | float | 0.75 (similarité cosinus ≥ → `present`) |
| `voix_seuil_verifier` | float | 0.55 (≥ → `a_verifier`) |
| `poids_visage`, `poids_voix` | float | 0.6 / 0.4 (mode combiné) |
| `seuil_absences` | int | 4 (situation critique d'un étudiant) |
| `maj_le`, `maj_par` | ts, str | |

Si le document n'existe pas, le backend utilise les valeurs par défaut de `.env`.

## 3. Sécurité (`firestore.rules`)

Le mobile n'accède jamais à Firestore. Les règles **refusent tout accès client** ;
le backend (Admin SDK) les contourne par construction.

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /{document=**} {
      allow read, write: if false;
    }
  }
}
```

Conséquences : aucun embedding (`embedding_visage`, `empreintes_voix`) ne peut
être lu depuis un téléphone, même avec un jeton valide.

## 4. Requêtes et index composites prévus

| Collection | Requête | Index |
|---|---|---|
| `seances` | `professeur_id ==` + `debut` plage / tri | (`professeur_id` ↑, `debut` ↑) |
| `seances` | `groupe_id ==` + `debut` plage | (`groupe_id` ↑, `debut` ↑) |
| `seances` | `professeur_id ==` + `statut ==` + `debut` ↓ (historique) | (`professeur_id` ↑, `statut` ↑, `debut` ↓) |
| `seances` | `statut ==` + `debut` plage (admin) | (`statut` ↑, `debut` ↑) |
| `absences` | `etudiant_id ==` + `debut` ↓ | (`etudiant_id` ↑, `debut` ↓) |
| `absences` | `seance_id ==` | champ simple |
| `reclamations` | `statut ==` + `cree_le` ↓ | (`statut` ↑, `cree_le` ↓) |
| `reclamations` | `etudiant_id ==` + `cree_le` ↓ | (`etudiant_id` ↑, `cree_le` ↓) |
| `notifications` | `utilisateur_id ==` + `cree_le` ↓ | (`utilisateur_id` ↑, `cree_le` ↓) |
| `notifications` | `utilisateur_id ==` + `lue ==` | (`utilisateur_id` ↑, `lue` ↑) |
| `journaux` | `type ==` + `cree_le` ↓ | (`type` ↑, `cree_le` ↓) ; `cree_le` ↓ seul = champ simple |
| `utilisateurs` | `role ==` + `nom` ↑ | (`role` ↑, `nom` ↑) |
| `etudiants` | `groupe_id ==` | champ simple |
| `affectations` | `professeur_id ==` ; `groupe_id ==` | champs simples |

## 5. Règles d'intégrité

1. **Absence unique** : ID `{seance_id}__{etudiant_id}` + écriture par `batch` ; rejouer une validation est refusé (`seance_deja_validee`).
2. **Validation atomique** : création des absences, mise à jour de la séance, notifications et journal dans un seul `batch`.
3. **Affectation obligatoire** : une séance n'est créée que si l'affectation `(professeur, module, groupe)` existe.
4. **Conflit horaire** : un professeur ou un groupe ne peut pas avoir deux séances qui se chevauchent.
5. **Suppression protégée** : filière, groupe, module ou affectation référencés par une autre donnée → 409 `ressource_referencee`.
6. **Comptes** — La route historique désactive le compte. La route dédiée `/definitif` réserve le profil (`suppression_en_cours=true`, accès bloqué), supprime l’UID dans Auth puis efface profil, données biométriques et notifications personnelles dans une transaction Firestore. Une interruption peut nécessiter une nouvelle confirmation. Les journaux restent conservés. Les références scolaires bloquent la suppression.
7. **Matricule unique** : vérifié dans une transaction à la création / modification.
8. **Biométrie** : enrôlement refusé sans `consentement_biometrique=true`. Les photos et audios ne sont jamais écrits sur disque ni en base : traités en mémoire puis libérés.

## 6. Énumérations (Dart ↔ API ↔ Firestore)

| Dart | Valeurs API / Firestore |
|---|---|
| `Role` | `admin`, `professeur`, `etudiant` |
| `AppelMode` | `manuel`, `visage`, `voix`, `combine` |
| `PresenceStatus` | `present`, `a_verifier`, `non_reconnu`, `absent` |
| `AbsenceStatut` | `non_justifiee`, `en_reclamation`, `justifiee` |
| `ReclamationStatut` | `en_attente`, `acceptee`, `refusee` |
| `NotifType` | `absence`, `reclamation`, `rappel`, `systeme` |
| `JournalType` | `validation`, `enrolement`, `compte`, `reclamation` |
| `JourEtat` | `present`, `absent`, `aujourdhui`, `a_venir`, `libre` |
| Motif de réclamation | `maladie`, `erreur_reconnaissance`, `retard_justifie`, `autre` |
