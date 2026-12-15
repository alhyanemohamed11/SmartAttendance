
# SmartAttendance — Tests manuels

Ce document définit les scénarios de validation
du mobile, du backend, de Firebase et des modules IA.

Les tests métier doivent être exécutés avant les tests IA.

Les scénarios vidéo représentent les comportements
attendus après implémentation.

## 1. Préparation

- Configurer Firebase.
- Démarrer FastAPI.
- Initialiser les données de démonstration.
- Connecter un téléphone Android.
- Lancer Flutter en mode réel.

```bash
flutter run
```

Surveiller le terminal Uvicorn pendant les tests.

Comptes :

| Compte | Rôle |
|---|---|
| scolarite@fstg.ac.ma | Admin |
| k.benjelloun@fstg.ac.ma | Professeur p1 |
| h.ouali@fstg.ac.ma | Professeur p2 |
| y.elidrissi@fstg.ac.ma | Étudiante e1 |

Utiliser le mot de passe choisi lors du seed.

## 2. Authentification

| Test | Action | Résultat attendu |
|---|---|---|
| 2.1 | Lancer flutter run | Mode réel |
| 2.2 | Mauvais mot de passe | Connexion refusée |
| 2.3 | Connexion étudiant | Accueil étudiant |
| 2.4 | Fermer et rouvrir l'application | Session restaurée |
| 2.5 | Déconnexion | Retour à Login |
| 2.6 | Connexion professeur | Accueil professeur |
| 2.7 | Connexion admin | Tableau de bord admin |
| 2.8 | Compte désactivé | Accès refusé |

## 3. Configuration du serveur

| Test | Action | Résultat attendu |
|---|---|---|
| 3.1 | Adresse correcte | Connexion réussie |
| 3.2 | Adresse incorrecte | Message d'erreur |
| 3.3 | Modifier le port | Nouvelle configuration utilisée |
| 3.4 | Enregistrer la configuration | Configuration persistée |
| 3.5 | Redémarrer l'application | Configuration restaurée |
| 3.6 | Arrêter FastAPI | Erreur sans plantage |
| 3.7 | Redémarrer FastAPI | Connexion rétablie |

## 4. Professeur — Appel manuel

Utiliser p1 en semaine ou p2 le samedi.

| Test | Action | Résultat attendu |
|---|---|---|
| 4.1 | Ouvrir l'accueil | Séances du jour |
| 4.2 | Ouvrir l'historique | Séances validées |
| 4.3 | Sélectionner une séance | Détails corrects |
| 4.4 | Choisir Manuel | Liste des étudiants |
| 4.5 | Modifier les statuts | Compteurs actualisés |
| 4.6 | Marquer Yasmine et un autre étudiant absents | Deux absents |
| 4.7 | Valider l'appel | Absences enregistrées |
| 4.8 | Rouvrir la séance | Séance non modifiable |
| 4.9 | Valider une deuxième fois | HTTP 409 |

Avec le groupe de démonstration de 23 étudiants,
le test 4.7 doit produire 21 présents et 2 absents.

## 5. Étudiant — Absences et réclamations

| Test | Action | Résultat attendu |
|---|---|---|
| 5.1 | Connexion Yasmine | Accueil étudiant |
| 5.2 | Consulter les statistiques | Assiduité actualisée |
| 5.3 | Consulter les notifications | Notification d'absence |
| 5.4 | Marquer comme lu | Badge actualisé |
| 5.5 | Consulter les absences | Nouvelle absence visible |
| 5.6 | Déposer une réclamation | Statut en réclamation |
| 5.7 | Réclamer une deuxième fois | Refus |

## 6. Admin — Réclamations

| Test | Action | Résultat attendu |
|---|---|---|
| 6.1 | Ouvrir le tableau de bord | Statistiques disponibles |
| 6.2 | Consulter les réclamations | Nouvelle réclamation visible |
| 6.3 | Accepter la réclamation | Statut acceptée |
| 6.4 | Connexion étudiant | Notification reçue |
| 6.5 | Consulter l'absence | Statut justifiée |

## 7. Admin — Gestion

| Test | Action | Résultat attendu |
|---|---|---|
| 7.1 | Créer un étudiant | Compte créé |
| 7.2 | Créer sans mot de passe | Mot de passe temporaire affiché |
| 7.3 | Réutiliser le même email | Refus |
| 7.4 | Désactiver un compte | Connexion refusée |
| 7.5 | Créer une filière | Filière disponible |
| 7.6 | Réutiliser le même code | Refus |
| 7.7 | Créer un module | Module disponible |
| 7.8 | Créer un groupe | Groupe disponible |
| 7.9 | Créer une affectation | Affectation disponible |
| 7.10 | Dupliquer une affectation | Refus |
| 7.11 | Créer une séance | Séance visible |
| 7.12 | Créer un conflit horaire | Refus |
| 7.13 | Modifier les seuils IA | Paramètres enregistrés |
| 7.14 | Seuil bas supérieur au seuil haut | Refus |

## 8. Enrôlement facial

À tester après intégration du module correspondant.

| Test | Action | Résultat attendu |
|---|---|---|
| 8.1 | Sélectionner un étudiant | Profil correct |
| 8.2 | Refuser le consentement | Enrôlement interdit |
| 8.3 | Capturer une photo valide | Photo acceptée |
| 8.4 | Capturer plusieurs photos | Maximum cinq |
| 8.5 | Photo sans visage | HTTP 422 aucun_visage |
| 8.6 | Photo avec plusieurs visages | HTTP 422 plusieurs_visages |
| 8.7 | Photo invalide | Erreur explicite |
| 8.8 | Envoyer des photos valides | Embedding de référence généré |
| 8.9 | Vérifier Firestore | Référence biométrique enregistrée |
| 8.10 | Vérifier le profil | enrole_visage=true |
| 8.11 | Vérifier la réponse API | Aucun embedding transmis |

## 9. Capture vidéo Flutter

À tester après adaptation du module caméra.

| Test | Action | Résultat attendu |
|---|---|---|
| 9.1 | Choisir Visage | Écran caméra |
| 9.2 | Refuser la permission | Message explicite |
| 9.3 | Autoriser la caméra | Caméra disponible |
| 9.4 | Démarrer l'enregistrement | Vidéo en cours |
| 9.5 | Vérifier le compteur | Durée affichée |
| 9.6 | Arrêter l'enregistrement | Vidéo disponible |
| 9.7 | Atteindre 15 secondes | Arrêt automatique |
| 9.8 | Prévisualiser | Vidéo lisible |
| 9.9 | Recommencer | Ancienne vidéo supprimée |
| 9.10 | Annuler | Retour sans plantage |
| 9.11 | Envoyer | Requête multipart |
| 9.12 | Couper le réseau | Message d'erreur |
| 9.13 | Terminer le parcours | Nettoyage des médias temporaires |

## 10. API de reconnaissance vidéo

Endpoint :

POST /api/reconnaissance

Champs multipart :

- seance_id
- video

| Test | Action | Résultat attendu |
|---|---|---|
| 10.1 | Vidéo MP4 valide | Validation du fichier réussie |
| 10.2 | Vidéo supérieure à 30 Mo | HTTP 413 |
| 10.3 | Format non autorisé | HTTP 415 |
| 10.4 | Champ video absent | HTTP 422 |
| 10.5 | Champ seance_id absent | HTTP 422 |
| 10.6 | Jeton absent | HTTP 401 |
| 10.7 | Jeton invalide | HTTP 401 |
| 10.8 | Compte étudiant | HTTP 403 |
| 10.9 | Séance d'un autre professeur | HTTP 403 |
| 10.10 | Séance déjà validée | HTTP 409 |
| 10.11 | Service IA indisponible | HTTP 503 |
| 10.12 | Revenir à l'appel manuel | Parcours disponible |

Les contrôles de propriété de séance doivent être
exécutés même si le moteur IA est indisponible.

## 11. Extraction des frames

Tests de la personne 1.

| Test | Action | Résultat attendu |
|---|---|---|
| 11.1 | Vidéo valide | Lecture réussie |
| 11.2 | Vidéo corrompue | HTTP 422 video_invalide |
| 11.3 | Vidéo de plus de 15 secondes | HTTP 422 video_invalide |
| 11.4 | Vidéo de 10 secondes | Extraction régulière |
| 11.5 | Vidéo à fréquence élevée | Nombre de frames limité |
| 11.6 | Vidéo de 15 secondes | Maximum 15 frames |
| 11.7 | Frame avec plusieurs visages | Visages détectés |
| 11.8 | Frame sans visage | Liste vide |
| 11.9 | Visage de mauvaise qualité | Rejet ou traitement adapté |
| 11.10 | Fin du traitement | Fichiers temporaires supprimés |

## 12. Embeddings faciaux

Tests de la personne 2.

| Test | Action | Résultat attendu |
|---|---|---|
| 12.1 | Charger FaceNet | Modèle disponible |
| 12.2 | Traiter un visage préparé | Vecteur de 512 dimensions |
| 12.3 | Vérifier la normalisation | Norme L2 proche de 1 |
| 12.4 | Traiter plusieurs photos | Référence calculée |
| 12.5 | Enrôler un étudiant | Référence enregistrée |
| 12.6 | Consentement absent | Enrôlement refusé |
| 12.7 | Vérifier la réponse | Aucun embedding exposé |

## 13. Reconnaissance faciale

Tests de la personne 3.

| Test | Action | Résultat attendu |
|---|---|---|
| 13.1 | Étudiant enrôlé visible | Proposition selon la distance |
| 13.2 | Distance <= seuil bas | present |
| 13.3 | Distance entre les seuils | a_verifier |
| 13.4 | Distance supérieure au seuil haut | non_reconnu |
| 13.5 | Même étudiant dans plusieurs frames | Une seule proposition |
| 13.6 | Visage inconnu | Pas d'identification forcée |
| 13.7 | Étudiant extérieur au groupe | Pas d'ajout au groupe |
| 13.8 | Étudiant non enrôlé | non_reconnu |
| 13.9 | Vidéo sans visage | Aucun présent proposé |
| 13.10 | Groupe complet | Une proposition par étudiant |

Mesurer les faux positifs, les faux négatifs
et le temps de traitement.

## 14. Intégration IA et reconnaissance vocale

Tests de la personne 4.

| Test | Action | Résultat attendu |
|---|---|---|
| 14.1 | Intégrer les modules faciaux | Pipeline complet |
| 14.2 | Envoyer une vidéo | Réponse ReconnaissanceOut |
| 14.3 | Enrôler une voix | Référence vocale enregistrée |
| 14.4 | Envoyer un audio valide | Proposition vocale |
| 14.5 | Audio invalide | Erreur explicite |
| 14.6 | Envoyer vidéo et audios | Résultat combiné |
| 14.7 | Moteur indisponible | HTTP 503 |

La reconnaissance vocale et combinée est testée
après stabilisation de la reconnaissance faciale.

## 15. Validation des résultats IA

| Test | Action | Résultat attendu |
|---|---|---|
| 15.1 | Recevoir les propositions | Affichage Flutter |
| 15.2 | Modifier un statut | Compteurs actualisés |
| 15.3 | Conserver a_verifier | Validation refusée |
| 15.4 | Conserver non_reconnu | Validation refusée |
| 15.5 | Omettre un étudiant | HTTP 422 appel_incomplet |
| 15.6 | Ajouter un étudiant hors groupe | HTTP 422 |
| 15.7 | Trancher tous les statuts | Validation autorisée |
| 15.8 | Valider | Absences enregistrées |
| 15.9 | Valider à nouveau | HTTP 409 |
| 15.10 | Consulter les notifications | Notifications créées |

## 16. Sécurité

| Test | Action | Résultat attendu |
|---|---|---|
| 16.1 | Requête sans jeton | HTTP 401 |
| 16.2 | Accès avec mauvais rôle | HTTP 403 |
| 16.3 | Accès à une autre séance | Refus |
| 16.4 | Lecture directe des embeddings depuis Flutter | Refus |
| 16.5 | Vérifier les réponses API | Aucun embedding |
| 16.6 | Vérifier Firestore | Aucune vidéo ni frame stockée |
| 16.7 | Vérifier les fichiers temporaires | Médias supprimés |
| 16.8 | Erreur pendant le traitement | Nettoyage effectué |

## 17. Tests de non-régression

Vérifier que les modifications IA n'affectent pas :

- L'authentification.
- La gestion des utilisateurs.
- La gestion du référentiel.
- La création des séances.
- L'appel manuel.
- L'historique.
- Les réclamations.
- Les notifications.
- Le mode simulation.

Lancer :

```bash
flutter run --dart-define=USE_MOCK=true
```

Le mode simulation doit rester disponible.

## 18. Tests automatiques

Backend :

```bash
python -m pytest
```

Mobile :

```bash
flutter analyze
flutter test
```

## 19. Réinitialisation des données

Uniquement sur un environnement de démonstration autorisé :

```bash
python -m scripts.seed --mot-de-passe "MOT_DE_PASSE_TEST" --reinitialiser
```

Les séances de démonstration couvrent trois semaines
avant et deux semaines après le jour du seed.

## 20. Signaler un échec

Indiquer :

- Le numéro du test.
- La branche et le commit utilisés.
- L'appareil utilisé.
- L'action effectuée.
- Le résultat attendu.
- Le résultat obtenu.
- Le message d'erreur Flutter.
- Le code HTTP.
- Les logs backend utiles.

Ne pas publier de jetons, clés Firebase Admin,
embeddings ou médias biométriques dans les rapports.
