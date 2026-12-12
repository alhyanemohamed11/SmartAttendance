# Lancer l'application en mode réel sur Android

Ce guide suppose que Firebase est déjà configuré (`docs/SETUP_FIREBASE.md`,
partie B) et que le backend tourne en mode Firebase. Ordre conseillé pour un
nouveau membre de l'équipe :

1. `docs/SETUP_FIREBASE.md` : accès au projet Firebase, clé du backend, `.env`.
2. Ce guide : Android Studio, téléphone ou émulateur, lancement de l'app.
3. `docs/TESTS_MANUELS.md` : vérifier que tout fonctionne.

> Le mode réel ne fonctionne que sur **Android**. Sur Chrome ou Linux, utiliser
> le mode simulation (`--dart-define=USE_MOCK=true`).

## 1. Installer Android Studio (une seule fois)

1. Installer Android Studio (Ubuntu) :

   ```bash
   sudo snap install android-studio --classic
   ```

   Au premier lancement, choisir l'installation **Standard** (SDK Android et
   émulateur).
2. **More Actions → SDK Manager → SDK Tools** : cocher **Android SDK
   Command-line Tools (latest)** → **Apply**.
3. Accepter les licences, puis vérifier :

   ```bash
   flutter doctor --android-licenses
   ```

   ```bash
   flutter doctor
   ```

   La ligne **Android toolchain** doit être cochée.
4. **Settings → Plugins** : installer **Flutter** (Dart s'installe avec), puis
   redémarrer.
5. **Settings → Languages & Frameworks → Flutter → Flutter SDK path** : le
   dossier de Flutter (ex. `/home/<vous>/development/flutter`).

## 2. Ouvrir le projet

1. **File → Open** → choisir le dossier **`SmartAttendance/mobile`** (pas la
   racine du dépôt).
2. Cliquer sur **Pub get** si un bandeau le propose (ou `flutter pub get`).
3. Vérifier que `mobile/android/app/google-services.json` est présent
   (`docs/SETUP_FIREBASE.md` §B.6). Sans lui, l'app affiche une erreur de
   configuration Firebase au démarrage.

## 3. Paramètres de lancement (`dart_defines.json`)

```bash
cd mobile
cp dart_defines.example.json dart_defines.json
```

| Clé | Valeur |
|---|---|
| `USE_MOCK` | `false` (mode réel) |
| `API_BASE_URL` | émulateur Android : `http://10.0.2.2:8000` ; vrai téléphone : `http://<IP du PC>:8000` |

L'IP du PC s'obtient avec `hostname -I` (première adresse, ex. `192.168.1.20`).
`dart_defines.json` est ignoré par Git : chacun a le sien.

> Ces valeurs sont figées **à la compilation** : après une modification,
> arrêter l'app (■ Stop) puis la relancer (▶ Run). Le *hot reload* ne suffit pas.

Dans Android Studio : menu **main.dart** (en haut) → **Edit
Configurations…** → **Additional run args** :

```
--dart-define-from-file=dart_defines.json
```

## 4. Choisir un appareil

### A. Émulateur Android

1. Ubuntu : activer l'accélération (une fois, puis se reconnecter à la
   session) :

   ```bash
   sudo apt install qemu-kvm && sudo adduser $USER kvm
   ```

2. **Device Manager → Create Virtual Device** → Pixel 7 → image **Google
   Play**, API 34 ou plus récente → **Finish**, puis ▶ pour le démarrer.
3. `API_BASE_URL` = `http://10.0.2.2:8000`.

### B. Téléphone par câble USB

1. Téléphone : **Paramètres → À propos du téléphone → Informations sur le
   logiciel** → toucher 7 fois **Numéro de version** (active les options de
   développement).
2. **Paramètres → Options de développement → Débogage USB** : activer.
3. Brancher le câble ; dans la notification USB, choisir **Transfert de
   fichiers**. Accepter **« Autoriser le débogage USB ? »** (cocher *Toujours
   autoriser*).
4. Vérifier :

   ```bash
   adb devices
   ```

   Attendu : `<numéro de série>   device`. Le téléphone apparaît alors dans
   le menu des appareils d'Android Studio (sinon : **Refresh**).

Si `adb devices` reste vide :

- `lsusb` ne montre pas le téléphone → le **câble** ne transmet pas de
  données (câble de charge seule) ou le port USB : en changer.
- `lsusb` le montre (Samsung : `04e8`) → règle USB manquante sous Ubuntu :

  ```bash
  echo 'SUBSYSTEM=="usb", ATTR{idVendor}=="04e8", MODE="0666", GROUP="plugdev"' | sudo tee /etc/udev/rules.d/51-android.rules
  ```

  ```bash
  sudo udevadm control --reload-rules && sudo udevadm trigger && adb kill-server && adb devices
  ```

  (autre marque : remplacer `04e8` par l'identifiant affiché par `lsusb`).
- Toujours rien : **Options de développement → Révoquer les autorisations de
  débogage USB**, débrancher, rebrancher, accepter la fenêtre.

### C. Téléphone sans câble (Wi-Fi, Android 11+)

Le téléphone et le PC doivent être sur le **même Wi-Fi**.

- **Depuis Android Studio** : menu des appareils → **Pair Devices Using
  Wi-Fi** → sur le téléphone, **Options de développement → Débogage sans fil
  → Associer l'appareil avec un code QR** → scanner.
- **En ligne de commande** : **Débogage sans fil → Associer l'appareil avec un
  code d'association**, puis :

  ```bash
  adb pair <IP du téléphone>:<port d'association>
  ```

  (saisir le code), puis avec l'adresse affichée sur l'écran principal de
  *Débogage sans fil* (autre port) :

  ```bash
  adb connect <IP du téléphone>:<port>
  ```

L'association se fait une fois ; après une mise en veille ou un redémarrage,
refaire seulement `adb connect` (le port change).

## 5. Lancer

1. Backend (terminal, dans `backend/`, environnement virtuel activé) :

   ```bash
   uvicorn app.main:create_app --factory --reload --host 0.0.0.0 --port 8000
   ```

   `--host 0.0.0.0` est **obligatoire** pour qu'un téléphone ou l'émulateur
   joigne le PC.
2. Vrai téléphone : ouvrir dans Chrome **sur le téléphone**
   `http://<IP du PC>:8000/health` → doit afficher `{"status":"ok"}`. Sinon,
   voir « Dépannage ».
3. Android Studio : choisir l'appareil → ▶ **Run**. Le premier build prend
   plusieurs minutes (téléchargement du NDK et des SDK).
4. Se connecter avec un compte de démonstration (mot de passe choisi lors du
   `seed.py`) : `scolarite@fstg.ac.ma` (admin), `k.benjelloun@fstg.ac.ma`
   (professeur, lundi → vendredi), `h.ouali@fstg.ac.ma` (professeur, samedi),
   `y.elidrissi@fstg.ac.ma` (étudiante).

Sans Android Studio, la même chose en ligne de commande :

```bash
flutter devices
```

```bash
flutter run -d <id de l'appareil> --dart-define-from-file=dart_defines.json
```

## Dépannage

| Symptôme | Solution |
|---|---|
| « Le serveur met trop de temps à répondre » à la connexion | Firebase a accepté la connexion mais le téléphone ne joint pas le backend : `API_BASE_URL` encore à `10.0.2.2` sur un vrai téléphone, backend sans `--host 0.0.0.0`, pare-feu (`sudo ufw allow 8000/tcp`) ou Wi-Fi qui isole les appareils (réseau d'école : utiliser le point d'accès du téléphone, puis refaire `hostname -I`) |
| Aucune ligne dans le terminal uvicorn quand on se connecte | L'app vise une autre adresse : corriger `dart_defines.json`, puis ■ Stop et ▶ Run |
| `POST /api/session 401 token_invalide` | `google-services.json` et la clé du backend ne viennent pas du même projet Firebase |
| `POST /api/session 403 profil_introuvable` | Compte créé à la main dans la console : créer les comptes par l'app (admin) ou `seed.py` |
| Erreur de configuration Firebase au démarrage de l'app | `google-services.json` absent de `mobile/android/app/` ou package ≠ `com.smartattendance.smart_attendance` ; **Build → Clean Project** puis relancer |
| Build : `camera_android_camerax … CallbackToFutureAdapter not found` | Corrigé dans `mobile/android/build.gradle.kts` (mettre à jour la branche) ; sinon `flutter clean` puis relancer |
| Build : `SDK XML versions up to 3…`, `plugins that apply Kotlin Gradle Plugin` | Avertissements sans effet ; mettre à jour *Android SDK Command-line Tools* dans le SDK Manager |
| L'appareil n'apparaît pas dans Android Studio | `adb devices` (voir §4.B), puis **Refresh** dans le menu des appareils ; vérifier le *Flutter SDK path* (§1.5) |
| Appel par visage ou voix : « service indisponible » | Normal tant que l'IA n'est pas branchée : l'app propose l'appel manuel |
