
# SmartAttendance — Lancer l'application sur Android

Ce guide explique comment lancer SmartAttendance
sur un téléphone Android ou un émulateur.

Le mode réel est le mode par défaut après application
de la nouvelle configuration Flutter.

## 1. Prérequis

- Flutter SDK.
- Android Studio.
- Android SDK.
- Android SDK Platform Tools.
- Python.
- Backend FastAPI configuré.
- Accès au projet Firebase.

Vérifier :

```bash
flutter doctor
```

Accepter les licences Android :

```bash
flutter doctor --android-licenses
```

## 2. Installer Android Studio

Installer Android Studio depuis le site officiel.

Sous Ubuntu, il est également possible d'utiliser :

```bash
sudo snap install android-studio --classic
```

Dans Android Studio :

1. Choisir l'installation Standard.
2. Ouvrir SDK Manager.
3. Installer Android SDK Command-line Tools.
4. Installer Android SDK Platform Tools.
5. Installer le plugin Flutter.
6. Configurer le chemin du Flutter SDK.

## 3. Configuration Firebase

Consulter SETUP_FIREBASE.md.

Vérifier la présence de :

mobile/android/app/google-services.json

Le backend doit également disposer de sa configuration
Firebase Admin dans backend/.env.

Le mobile et le backend doivent utiliser
le même projet Firebase.

## 4. Ouvrir le projet

Dans Android Studio :

File > Open > SmartAttendance/mobile

Ou dans un terminal :

```bash
cd SmartAttendance/mobile
flutter pub get
```

Le dossier mobile contient pubspec.yaml.

## 5. Connecter un téléphone Android

### Connexion USB

1. Ouvrir les paramètres du téléphone.
2. Accéder aux informations du téléphone.
3. Appuyer sept fois sur le numéro de build.
4. Activer les options développeur.
5. Activer le débogage USB.
6. Brancher le téléphone au PC.
7. Accepter l'autorisation de débogage.

Vérifier :

```bash
adb devices
flutter devices
```

Le téléphone doit apparaître avec le statut device.

### Connexion Wi-Fi

Pour Android 11 ou plus récent :

1. Connecter le téléphone et le PC au même réseau.
2. Activer le débogage sans fil.
3. Sélectionner l'association par code.

```bash
adb pair IP_TELEPHONE:PORT_ASSOCIATION
```

Saisir le code affiché sur le téléphone.

Puis :

```bash
adb connect IP_TELEPHONE:PORT_CONNEXION
```

Vérifier :

```bash
adb devices
```

Les ports d'association et de connexion peuvent être différents.

### Émulateur Android

Dans Android Studio :

1. Ouvrir Device Manager.
2. Créer un appareil virtuel.
3. Choisir une image Android avec Google Play.
4. Démarrer l'émulateur.

Sous Ubuntu, si nécessaire :

```bash
sudo apt install qemu-kvm
sudo adduser $USER kvm
```

Se reconnecter à la session après cette configuration.

## 6. Démarrer FastAPI

Ouvrir un premier terminal.

### Windows PowerShell

```powershell
cd backend
.\.venv\Scripts\Activate.ps1
python -m uvicorn app.main:create_app --factory --host 0.0.0.0 --port 8000 --reload
```

### Windows CMD

```cmd
cd backend
.venv\Scripts\activate.bat
python -m uvicorn app.main:create_app --factory --host 0.0.0.0 --port 8000 --reload
```

### Linux

```bash
cd backend
source .venv/bin/activate
python -m uvicorn app.main:create_app --factory --host 0.0.0.0 --port 8000 --reload
```

Vérifier dans le navigateur :

http://localhost:8000/health

Réponse attendue :

```json
{"status": "ok"}
```

Documentation API :

http://localhost:8000/docs

Garder le terminal backend ouvert.

## 7. Récupérer l'adresse IP du PC

### Windows

```cmd
ipconfig
```

### Linux

```bash
hostname -I
```

Relever l'adresse IPv4 du réseau utilisé.

Exemple :

192.168.1.105

Depuis le navigateur du téléphone, tester :

http://192.168.1.105:8000/health

Adapter cette adresse à celle du PC.

Si la connexion échoue, vérifier le réseau et le pare-feu.

Ne pas désactiver complètement le pare-feu.

## 8. Lancer Flutter

Ouvrir un deuxième terminal depuis la racine du projet.

```bash
cd mobile
flutter pub get
flutter run
```

Si plusieurs appareils sont disponibles :

```bash
flutter devices
flutter run -d DEVICE_ID
```

Le mode réel est activé par défaut.

Il n'est plus nécessaire d'utiliser :

--dart-define=USE_MOCK=false

Dans Android Studio, sélectionner l'appareil
puis cliquer sur Run.

## 9. Configurer le serveur depuis Login

1. Ouvrir SmartAttendance.
2. Ouvrir la configuration du serveur.
3. Saisir l'adresse IP du PC.
4. Saisir le port 8000.
5. Configurer HTTPS.
6. Tester la connexion.
7. Enregistrer.
8. Revenir à Login.

| Appareil | Adresse |
|---|---|
| Émulateur Android | 10.0.2.2 |
| Téléphone physique | Adresse IPv4 du PC |

Le port par défaut est 8000.

L'adresse localhost sur le téléphone désigne
le téléphone lui-même et non le PC.

La configuration dynamique permet de modifier l'adresse
du serveur sans recompiler l'application.

Pour les tests locaux, HTTP est réservé au mode debug
avec des données fictives.

Pour les données réelles, utiliser HTTPS.

## 10. Configuration facultative à la compilation

Le fichier dart_defines.json reste facultatif.

Il peut être utilisé pour définir des valeurs spécifiques
à la compilation.

```bash
flutter run --dart-define-from-file=dart_defines.json
```

Les valeurs définies à la compilation nécessitent
un redémarrage complet après modification.

Le hot reload ne suffit pas.

## 11. Connexion

Comptes de démonstration :

| Rôle | Email |
|---|---|
| Admin | scolarite@fstg.ac.ma |
| Professeur | k.benjelloun@fstg.ac.ma |
| Professeur | h.ouali@fstg.ac.ma |
| Étudiant | y.elidrissi@fstg.ac.ma |

Utiliser le mot de passe choisi lors de l'exécution
du script seed.py.

## 12. Tester l'appel manuel

1. Se connecter en professeur.
2. Sélectionner une séance.
3. Choisir le mode Manuel.
4. Modifier les statuts.
5. Valider l'appel.

Ce parcours doit fonctionner indépendamment de l'IA.

## 13. Tester l'appel facial

Après implémentation de la capture vidéo :

1. Se connecter en professeur.
2. Sélectionner une séance.
3. Choisir le mode Visage.
4. Autoriser la caméra.
5. Enregistrer une courte vidéo.
6. Arrêter l'enregistrement.
7. Prévisualiser la vidéo.
8. Envoyer la vidéo à FastAPI.

Contraintes :

- MP4.
- 15 secondes maximum.
- 30 Mo maximum.
- Résolution cible : 720p.

Tant que le moteur IA n'est pas disponible,
le backend peut retourner une erreur 503.

Dans ce cas, utiliser l'appel manuel.

Après intégration IA, vérifier les propositions
avant de valider l'appel.

## 14. Tester le mode simulation

```bash
flutter run --dart-define=USE_MOCK=true
```

Sur Chrome :

```bash
flutter run -d chrome --dart-define=USE_MOCK=true
```

Ce mode ne nécessite pas de backend ni de Firebase.

## 15. Dépannage

### Téléphone non détecté

```bash
adb kill-server
adb start-server
adb devices
```

Vérifier :

- Le câble USB.
- Le débogage USB.
- L'autorisation de connexion.
- Les pilotes USB sous Windows.

Sous Linux, utiliser lsusb pour vérifier la détection.

### Backend inaccessible

Vérifier :

- Le backend est démarré.
- L'adresse IP est correcte.
- Le port est correct.
- Le serveur écoute sur 0.0.0.0.
- Le téléphone peut joindre le PC.
- Le pare-feu autorise la connexion.

### Erreur token_invalide

Vérifier que Firebase côté mobile et côté backend
utilisent le même projet.

### Erreur profil_introuvable

Vérifier que l'utilisateur possède un document
utilisateurs/{uid} dans Firestore.

### Erreur Firebase au démarrage

Vérifier google-services.json et l'identifiant
de l'application Android.

### Erreur de compilation

```bash
flutter clean
flutter pub get
flutter run
```

### Service IA indisponible

Utiliser l'appel manuel.

### Erreur de caméra

Vérifier les permissions Android et fermer
les autres applications utilisant la caméra.

## 16. Tests complémentaires

Consulter TESTS_MANUELS.md pour vérifier
les parcours complets.
