# SmartAttendance — Périmètre de la branche Frontend Mobile

> Branche de travail : `feature/frontend-mobile`  
> Périmètre : application Flutter située dans `mobile/`.

## 1. Objectif de la branche

Cette branche regroupe le travail de la personne responsable du frontend mobile. L'objectif est de faire évoluer la maquette Flutter vers une application connectée aux services réels du projet, tout en conservant le design, la navigation et les fonctionnalités déjà présentes.

Ce document décrit les tâches à couvrir dans cette branche. Il ne constitue pas une déclaration d'achèvement : chaque étape devra être vérifiée et validée au fur et à mesure du développement.

## 2. Règles importantes

1. Tu travailles exclusivement dans `mobile/`.
2. Ne modifie aucun fichier du dossier `backend/`.
3. Ne développe aucune fonctionnalité IA pour le moment.
4. Respecte les contrats existants :
   - `docs/CONTRAT_FIRESTORE.md`
   - `docs/CONTRAT_API.md`
5. Ne modifie pas arbitrairement les contrats API ou Firestore.
6. Ne recommence pas les fonctionnalités déjà développées.
7. Préserve le design actuel de l'application.
8. Ne supprime pas les fonctionnalités existantes.

## 3. État actuel du projet

Les étapes précédentes ont permis de mettre en place une première version de l'application Flutter comprenant notamment :

- Les principales interfaces Flutter.
- Les dashboards étudiant, professeur et administrateur.
- Les écrans de gestion des absences.
- Les écrans de réclamation.
- Les écrans de gestion des utilisateurs.
- Les écrans de choix des modes de présence.
- La navigation initiale avec `go_router`.
- Les premiers modèles et repositories fictifs (`Fake...Repository`).
- Les premières dépendances Flutter.

Les interfaces sont principalement des maquettes. La persistance réelle, l'authentification et la connexion aux services doivent encore être intégrées ou vérifiées.

## 4. Périmètre de travail Frontend — 10 étapes

Les dix étapes ci-dessous représentent le travail à couvrir et à vérifier dans la branche frontend. Aucun statut « terminé » n'est présumé par ce document.

| Étape | Description | Travail attendu |
|---|---|---|
| F1 | Socle technique | Vérifier et consolider la structure Flutter, les dépendances, la configuration, le thème et la navigation existante. |
| F2 | Modèles enrichis et JSON | Vérifier les modèles, les champs nécessaires, la sérialisation et la désérialisation JSON en cohérence avec les contrats. |
| F3 | Authentification et session réelle | Intégrer le parcours de connexion, la gestion de session, le stockage sécurisé du jeton et la navigation selon le rôle. |
| F4 | Interfaces de gestion P1 | Compléter les formulaires et écrans de gestion des séances, modules, groupes, filières, affectations et étudiants. |
| F5 | Repositories API et providers | Remplacer progressivement les repositories fictifs par les repositories API et connecter les providers Riverpod, tout en conservant `USE_MOCK`. |
| F6 | Espace professeur | Connecter les écrans professeur aux données réelles : séances, appel manuel, validation et historique selon les endpoints disponibles. |
| F7 | Espace étudiant | Connecter les écrans étudiant aux données réelles : absences, détails, réclamations et notifications selon les endpoints disponibles. |
| F8 | Espace administrateur | Connecter les écrans administrateur aux opérations de gestion des utilisateurs, groupes, modules, filières, affectations, séances et réclamations. |
| F9 | Préparation IA côté mobile | Préparer uniquement les éléments mobiles prévus au contrat, notamment caméra, permissions et transmission multipart ; ne pas implémenter de reconnaissance IA. |
| F10 | Tests et documentation | Ajouter ou compléter les tests Flutter, vérifier les parcours et documenter la configuration et l'utilisation du mobile. |

## 5. Détail des interfaces de gestion à compléter

### 5.1 Création d'une séance

Prévoir un formulaire permettant de renseigner :

- le module ;
- le groupe ;
- la date ;
- l'heure de début ;
- l'heure de fin ;
- la salle.

Le formulaire doit gérer la validation des champs et les états de chargement et d'erreur lors de l'enregistrement.

### 5.2 Gestion des modules

- Ajouter un module.
- Saisir les informations prévues par le contrat.
- Afficher les modules existants et permettre les opérations prévues par les endpoints disponibles.

### 5.3 Gestion des groupes et filières

- Ajouter un groupe.
- Ajouter une filière.
- Respecter les relations et identifiants définis dans le contrat Firestore.

### 5.4 Gestion des affectations

Prévoir l'ajout d'une affectation associant :

- un professeur ;
- un module ;
- un groupe.

### 5.5 Gestion des séances côté administrateur

Ajouter une vue permettant à l'administrateur de consulter et gérer les séances selon les opérations disponibles.

`groupes_modules_screen` est actuellement une vue en lecture seule : elle ne remplace pas une interface de gestion des séances ni les formulaires de création et de modification nécessaires.

### 5.6 Formulaire étudiant

Compléter `user_form_screen` pour permettre notamment de renseigner le matricule et le groupe de l'étudiant, conformément aux modèles et contrats du projet.

## 6. Authentification, réseau et gestion d'état

Le frontend doit intégrer les services mobiles prévus par l'architecture du projet :

- `Dio` pour les requêtes HTTP vers FastAPI.
- Un intercepteur ajoutant `Authorization: Bearer <jeton>` aux requêtes protégées.
- `flutter_secure_storage` pour stocker le jeton de manière sécurisée.
- Riverpod pour gérer les états de chargement, de succès et d'erreur.
- Une gestion cohérente des délais et des erreurs réseau.
- `go_router` pour la navigation et les redirections selon le rôle.

Les contrôles d'accès doivent également être appliqués côté serveur. Le masquage d'un écran dans Flutter ne remplace pas une autorisation backend.

## 7. Repositories et mode mock

- Examiner les repositories `Fake...Repository` existants avant toute modification.
- Ne pas supprimer les fonctionnalités actuellement alimentées par les mocks avant d'avoir préparé leur remplacement.
- Ajouter les repositories connectés à l'API en respectant `docs/CONTRAT_API.md`.
- Conserver `USE_MOCK` afin de pouvoir utiliser le mode mock pour la démonstration et les tests.
- Éviter de dupliquer la logique métier dans les widgets.
- Centraliser les appels réseau dans la couche data prévue par l'architecture.

## 8. Préparation caméra — sans développement IA

La préparation mobile peut inclure les éléments suivants, conformément au cahier des charges :

- Intégration de la caméra réelle.
- Gestion des permissions Android.
- Possibilité de capturer une à cinq photos.
- Redimensionnement avec un côté le plus long de 1600 pixels maximum.
- Compression en JPEG qualité 80.
- Préparation de l'envoi des fichiers en `multipart/form-data` vers l'API.
- Gestion des erreurs de permission, de capture et d'envoi.
- Conservation temporaire des fichiers et suppression après envoi lorsque le flux le permet.

**Limite de cette étape :** le frontend prépare la capture et le transfert des médias. La détection des visages, l'extraction des embeddings, la comparaison et la reconnaissance vocale ne font pas partie de cette branche à ce stade.

## 9. Tests et critères de vérification

Prévoir notamment :

- tests des modèles et de la sérialisation JSON ;
- tests des repositories et des providers ;
- tests des formulaires et de leurs validations ;
- tests des états de chargement, succès et erreur ;
- tests de navigation et de redirection selon le rôle ;
- tests des parcours étudiant, professeur et administrateur ;
- tests du mode `USE_MOCK` ;
- vérification de la compatibilité avec les contrats API et Firestore.

## 10. Conditions de fin de branche

Avant de considérer le travail frontend comme prêt à être intégré :

- les dix étapes F1 à F10 ont été examinées et les tâches prévues pour cette branche sont traitées ou explicitement signalées comme bloquées ;
- les interfaces existantes sont préservées ;
- les écrans de gestion manquants sont ajoutés ;
- l'authentification et la session mobile sont intégrées avec les services disponibles ;
- les repositories et providers utilisent les services réels lorsque les endpoints sont disponibles ;
- `USE_MOCK` reste utilisable ;
- les parcours des trois rôles sont vérifiés ;
- la préparation caméra reste limitée à la capture et au transfert, sans reconnaissance IA ;
- les tests et la documentation frontend sont mis à jour ;
- aucun fichier du dossier `backend/` n'a été modifié dans cette branche ;
- les contrats communs n'ont pas été modifiés sans validation collective.

## 11. Rappel du périmètre

Le responsable frontend intervient dans `mobile/`. Le développement des endpoints, des règles métier backend et de la configuration Firestore relève des autres responsabilités de l'équipe. Les intégrations doivent se faire à travers les contrats partagés et les endpoints convenus.

---

*SmartAttendance — Frontend Mobile*
