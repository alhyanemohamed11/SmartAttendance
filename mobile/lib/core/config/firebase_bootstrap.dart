import 'package:firebase_core/firebase_core.dart';

import 'app_config.dart';

/// Initialise Firebase une seule fois, au démarrage.
///
/// Sur Android, la configuration vient de `android/app/google-services.json`
/// (plugin Gradle Google Services) : aucun `firebase_options.dart` ni secret
/// dans le code.
class FirebaseBootstrap {
  const FirebaseBootstrap._();

  /// Renvoie `null` si tout va bien (ou en mode `USE_MOCK`), sinon le
  /// message d'erreur, affiché par `ConfigErrorApp`.
  static Future<String?> init() async {
    if (AppConfig.useMock) return null;
    try {
      await Firebase.initializeApp();
      return null;
    } catch (e) {
      return e.toString();
    }
  }
}
