# Emails : absences (Gmail) et mot de passe oublié (Firebase)

Deux fonctionnalités indépendantes :

| Fonctionnalité | Qui envoie | Configuration |
|---|---|---|
| Absence enregistrée, seuil d'absences atteint | Backend FastAPI, via le SMTP de Gmail | `backend/.env` (désactivé par défaut) |
| Mot de passe oublié | Firebase Authentication | Console Firebase (rien dans le code) |

Un email n'arrive que si le compte a une **vraie adresse** : les comptes de
démonstration (`@fstg.ac.ma`) sont fictifs. Pour tester, créer depuis
l'espace admin un compte avec une adresse Gmail réelle.

---

## 1. Emails d'absence (backend)

### Quand

- Une absence est validée par le professeur (`POST /api/absences/valider`) :
  un email « Absence enregistrée · <module> » par étudiant absent.
- L'étudiant atteint le seuil d'absences du module : un email « Seuil
  d'absences atteint · <module> », au même moment que la notification
  `rappel` de l'application.

Les emails partent **après** l'enregistrement de l'appel, dans un fil
séparé : un échec (réseau, quota, adresse refusée) est écrit dans les
journaux mais n'annule jamais l'appel. Aucun score ni donnée biométrique
n'est envoyé.

### Compte expéditeur (une seule fois)

1. Créer un compte Gmail dédié à l'application (pas un compte personnel).
2. Activer la **validation en deux étapes** :
   <https://myaccount.google.com/signinoptions/two-step-verification>.
3. Créer un **mot de passe d'application** :
   <https://myaccount.google.com/apppasswords> → nom « SmartAttendance » →
   Google affiche 16 lettres. Les copier **sans les espaces**.

Ce mot de passe d'application ne va que dans `backend/.env` (jamais dans
Git, jamais dans une discussion). En cas de fuite : le révoquer sur la même
page et en créer un autre.

### `backend/.env`

```env
EMAIL_ENABLED=true
SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_USER=adresse-du-compte-dedie@gmail.com
SMTP_PASSWORD=les16lettressansespaces
EMAIL_FROM_NAME=SmartAttendance
```

Au démarrage, le journal affiche `Emails activés : expéditeur … via
smtp.gmail.com:587`. Avec `EMAIL_ENABLED=true` sans `SMTP_USER` ou
`SMTP_PASSWORD`, le backend refuse de démarrer (message explicite).

### Limites

- Gmail gratuit : environ 500 destinataires par jour, largement assez pour
  des appels de groupes de 20 à 30 étudiants.
- Les journaux n'écrivent jamais l'adresse email, seulement l'UID.

---

## 2. Mot de passe oublié (Firebase)

L'écran de connexion propose « Mot de passe oublié ? ». L'application
demande à Firebase d'envoyer un **lien sécurisé à usage unique** (valable
une heure) ; la page de choix du nouveau mot de passe est hébergée par
Firebase. Le message affiché est le même que l'adresse ait un compte ou
non (on ne révèle pas quels emails sont inscrits). Fonctionne pour tous les
rôles : étudiant, professeur, administrateur.

### Console Firebase (une seule fois)

1. **Authentication → Templates → Password reset** : vérifier le nom de
   l'expéditeur (ex. « SmartAttendance ») et l'objet. La langue française
   est demandée par l'application à chaque envoi.
2. **Authentication → Settings → User actions** : laisser **Email enumeration
   protection** activée.

L'expéditeur est `noreply@<projet>.firebaseapp.com`. Le premier email peut
arriver dans les **Spams** : le marquer « Non spam ».

---

## 3. Tester

1. Admin → créer un étudiant de SIT2 – G1 avec une adresse Gmail réelle
   (noter le mot de passe temporaire affiché).
2. Mot de passe oublié : déconnexion → « Mot de passe oublié ? » → saisir
   cette adresse → ouvrir l'email → choisir un nouveau mot de passe → se
   connecter avec.
3. Absence : `EMAIL_ENABLED=true` dans `backend/.env`, redémarrer le
   backend → professeur → appel d'une séance de SIT2 – G1 → marquer ce
   compte absent → valider → l'email « Absence enregistrée » arrive en
   quelques secondes (journal : `Email envoyé uid=…`).
