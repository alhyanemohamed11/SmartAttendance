# SmartAttendance — Semaine 1 : maquettes Flutter

Application mobile de gestion des présences (FST Marrakech · filière SIT).
Livrable de la **semaine du 07/12** : conception et réalisation des maquettes avec Flutter.
Tous les écrans des 3 rôles fonctionnent avec des **données fictives**.

---

## 1. Lancer le projet

1. Dézipper le dossier, puis **Android Studio → Open →** choisir le dossier `smart_attendance`.
2. Ouvrir un terminal dans le dossier et lancer :
   ```bash
   flutter pub get
   flutter run
   ```
   (téléphone Android branché en USB, débogage USB activé).
3. Écran de connexion : choisir **Admin**, **Professeur** ou **Étudiant**, puis « Se connecter ».
   Le mot de passe est pré-rempli : n'importe quel mot de passe de 4 caractères ou plus fonctionne.

> Les polices (Fraunces, DM Sans, JetBrains Mono) sont téléchargées au premier lancement.
> Le téléphone doit donc avoir Internet la première fois.

### En cas d'erreur Gradle (version d'Android Gradle Plugin, Kotlin…)
Le dossier `android/` a été écrit à la main pour les versions récentes de Flutter.
Si ta version de Flutter n'est pas d'accord avec les versions choisies, régénère-le :
```bash
rm -rf android
flutter create --platforms=android --org ma.fstg --project-name smart_attendance .
flutter run
```
Le code Dart (`lib/`) n'est pas touché par cette commande.

---

## 2. Parcours de démo (≈ 3 minutes)

**Professeur**
1. Accueil → carte « Prochaine séance » → **Lancer l'appel**.
2. Mode **Visage** → caméra (prendre 2–3 photos) → **Analyser**.
3. Écran d'analyse : OpenCV → MTCNN → FaceNet → distance euclidienne, avec les visages détectés en direct.
4. Résultats : 17 présents proposés, **3 à vérifier** (obligatoire avant de valider), 4 non reconnus.
5. Valider → écran de confirmation. La séance passe à « validée » sur l'accueil.
6. Bonus : mode **Manuel** → bouton « cartes » en haut à droite → **mode rafale** (glisser à droite = présent).
7. Bonus : interrupteur « Simuler une panne du service IA » → écran de repli vers l'appel manuel.

**Administrateur** : tableau de bord, comptes (+ création), **enrôlement facial en 3 étapes avec consentement**
(essayer « simuler 2 visages »), réclamations (accepter / refuser), Plus → **Paramètres IA** (seuils 0,90 / 1,10).

**Étudiant** : assiduité, série de présence, pastilles de la semaine, modules proches du seuil,
absences → détail → **réclamation** (motif + justificatif), notifications.

---

## 3. Architecture (conforme au cahier des charges §4.1)

```
lib/
├── main.dart / app.dart          ProviderScope + MaterialApp.router
├── core/
│   ├── theme/                    palette « Majorelle », typographies, thème Material 3
│   ├── router/                   go_router + redirection selon le rôle + barre de navigation
│   ├── models/                   modèles (tables de la section 9)
│   ├── mock/                     données fictives de la semaine 1
│   ├── utils/                    dates en français
│   └── widgets/                  composants communs (cartes, puces de statut, anneaux, zellige…)
└── features/
    ├── auth/      data/ application/ presentation/   splash, connexion, profil
    ├── prof/      data/ application/ presentation/   séances, appel manuel, caméra, analyse, validation
    ├── admin/     data/ application/ presentation/   tableau de bord, comptes, enrôlement, réclamations
    └── etudiant/  data/ application/ presentation/   accueil, absences, réclamation, notifications
```

- **Gestion d'état** : Riverpod (`Notifier`, `FutureProvider` → états chargement / succès / erreur).
- **Navigation** : go_router, un `ShellRoute` par rôle. Un rôle ne peut pas ouvrir les routes d'un autre.
- **Données** : chaque fonctionnalité passe par un `abstract class …Repository`. Pour l'instant, c'est l'implémentation
  `Fake…Repository` qui répond.

### Semaine 2 : brancher l'API
Créer `ApiProfRepository implements ProfRepository` (Dio + FastAPI), puis changer **une seule ligne** :
```dart
final profRepositoryProvider = Provider<ProfRepository>((ref) => ApiProfRepository(ref.watch(dioProvider)));
```
Les écrans ne changent pas.

---

## 4. Identité visuelle

- **Palette Majorelle** (inspirée du Jardin Majorelle de Marrakech) : bleu `#2343C8`, safran `#F2A900`,
  sable `#F5F0E8`, terre cuite `#C8553D`, vert palmier `#2C7A57`.
- **Motif zellige** (étoile à 8 branches) dessiné en `CustomPainter` : logo, en-têtes, splash.
- **Typographie** : Fraunces (titres), DM Sans (texte), JetBrains Mono (données techniques).
- Statuts toujours codés de la même façon : Présent (vert), À vérifier (safran), Non reconnu (ardoise), Absent (terre cuite).

## 5. Tests
```bash
flutter test
```

Pour un code bien formaté avant de pousser sur Git : `dart format lib test`
