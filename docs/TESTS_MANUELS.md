# Tests manuels en mode réel

À faire sur Android, en mode réel (`docs/LANCER_APP_ANDROID.md`), avec les
données de `backend/scripts/seed.py`. Les tests **s'enchaînent** (le
professeur fait l'appel → l'étudiante réclame → l'admin traite) : les faire
dans l'ordre.

Les tests automatiques vérifient déjà les règles côté backend (`pytest`) et
mobile (`flutter test`) ; ceux-ci vérifient que **téléphone + Firebase +
backend** fonctionnent ensemble.

Comptes (mot de passe choisi au `seed.py`) :

| Compte | Rôle |
|---|---|
| `scolarite@fstg.ac.ma` | admin |
| `k.benjelloun@fstg.ac.ma` | professeur p1 (cours du lundi au vendredi) |
| `h.ouali@fstg.ac.ma` | professeur p2 (cours le samedi) |
| `y.elidrissi@fstg.ac.ma` | étudiante e1, groupe SIT2 – G1 |

Pendant les tests, surveiller le terminal uvicorn : chaque action doit
afficher une ligne `200`, `201` ou `204`.

## 1. Connexion

| # | Action | Résultat attendu |
|---|---|---|
| 1.1 | Se connecter avec un mauvais mot de passe | Message d'erreur, on reste sur l'écran de connexion |
| 1.2 | Se connecter en étudiante | Accueil étudiant ; `POST /api/session 200` dans uvicorn |
| 1.3 | Fermer complètement l'app puis la rouvrir | Session restaurée, sans nouvelle connexion |
| 1.4 | Se déconnecter puis se connecter en professeur | Écrans du professeur, aucune donnée de l'étudiante |

## 2. Professeur : appel

Avec p1 en semaine, ou p2 le samedi.

| # | Action | Résultat attendu |
|---|---|---|
| 2.1 | Accueil | Séances du jour, non validées |
| 2.2 | Séances, puis Historique | Séances passées validées, avec le nombre de présents |
| 2.3 | Ouvrir une séance du jour, choisir **Visage** | Écran « IA indisponible », puis proposition d'appel manuel (normal sans IA) |
| 2.4 | Choisir l'appel **manuel** | 23 étudiants, tous absents par défaut |
| 2.5 | Tout le monde présent sauf **Yasmine El Idrissi** et un autre étudiant | Compteurs mis à jour |
| 2.6 | Valider l'appel | Confirmation : 21 présents, 2 absents |
| 2.7 | Rouvrir cette séance | Validée, non modifiable |

## 3. Étudiante : absence et réclamation

| # | Action | Résultat attendu |
|---|---|---|
| 3.1 | Accueil | Assiduité, série, semaine lundi → samedi, statistiques par module |
| 3.2 | Notifications | « Absence enregistrée » (séance du test 2.6), non lue |
| 3.3 | Ouvrir la notification, tout marquer comme lu | Le badge disparaît |
| 3.4 | Absences | L'absence du test 2.6 en tête, « non justifiée » |
| 3.5 | Ouvrir l'absence → Faire une réclamation → **Maladie** + description | Envoyée ; l'absence passe « en réclamation » |
| 3.6 | Deuxième réclamation sur la même absence | Refusée (une seule par absence) |

## 4. Admin : traitement de la réclamation

| # | Action | Résultat attendu |
|---|---|---|
| 4.1 | Tableau de bord | Taux global, barres de la semaine, effectifs, journal avec « a validé l'appel » |
| 4.2 | Réclamations | 2 en attente (celle du seed et la vôtre) |
| 4.3 | Ouvrir la vôtre → **Accepter** avec une réponse | Statut « acceptée » |
| 4.4 | Se reconnecter en étudiante | Notification « Réclamation acceptée » ; absence « justifiée » |

## 5. Admin : gestion

| # | Action | Résultat attendu |
|---|---|---|
| 5.1 | Utilisateurs → Nouveau : étudiant, groupe SIT2 – G2, **sans** mot de passe | Créé ; mot de passe temporaire affiché une seule fois |
| 5.2 | Se connecter avec ce compte | Connexion acceptée (compte créé dans Firebase Auth) |
| 5.3 | Recréer un compte avec le même email | Refusé : email déjà utilisé |
| 5.4 | Désactiver ce compte, puis essayer de s'y connecter | Connexion refusée |
| 5.5 | Créer une filière avec le code `SIT` | Refusé : code existant |
| 5.6 | Créer un module dans la filière SIT | Visible dans Groupes et modules |
| 5.7 | Affectation p1 → ce module → SIT2 – G1 | Créée ; la même une deuxième fois est refusée |
| 5.8 | Séances → Nouvelle : p1, ce module, SIT2 – G1, demain | Créée ; visible chez p1 |
| 5.9 | Deuxième séance au **même créneau** pour p1 | Refusé : conflit horaire |
| 5.10 | Paramètres : seuil d'absences à 3 → Enregistrer | Enregistré ; visible dans le journal |
| 5.11 | Paramètres : seuil bas ≥ seuil haut | Refusé (validation) |

## 6. Sécurité et robustesse

| # | Action | Résultat attendu |
|---|---|---|
| 6.1 | Arrêter uvicorn (Ctrl+C), rafraîchir un écran | Message d'erreur clair, pas de plantage |
| 6.2 | Relancer uvicorn, réessayer | Les données reviennent |
| 6.3 | Console Firebase → Firestore | Nouvelles absences, réclamations, notifications présentes ; aucun champ `embedding` |
| 6.4 | Couper le Wi-Fi du téléphone pendant une action | Message réseau, pas de plantage |

## Signaler un échec

Noter : le numéro du test, ce qui s'affiche sur le téléphone, et la ligne du
terminal uvicorn (avec le code `4xx` / `5xx`).

Les séances de démonstration couvrent 3 semaines avant et 2 semaines après le
jour du `seed.py`. Pour retrouver des séances « aujourd'hui » plus tard :

```bash
python -m scripts.seed --mot-de-passe '<mot de passe>' --reinitialiser
```
