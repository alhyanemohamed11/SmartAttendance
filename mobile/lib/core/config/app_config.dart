/// Configuration de l'application, lue à la compilation avec `--dart-define`.
///
/// Exemples :
///   flutter run                                  (mode fictif, par défaut)
///   flutter run --dart-define=USE_MOCK=false     (vraie API + Firebase)
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
///   flutter run --dart-define-from-file=dart_defines.json
///
/// Aucun secret ici : l'identité passe par Firebase Auth (jeton envoyé en
/// Bearer) et la configuration Firebase vient de `google-services.json`.
class AppConfig {
  const AppConfig._();

  /// `true` (défaut) : l'app utilise les `Fake…Repository` (données fictives
  /// en mémoire), sans Firebase ni backend. C'est le mode de travail tant que
  /// l'API FastAPI n'est pas disponible.
  ///
  /// Quand le backend et Firebase seront prêts, lancer avec
  /// `--dart-define=USE_MOCK=false` (ou changer ce défaut en `false`).
  static const bool useMock = bool.fromEnvironment(
    'USE_MOCK',
    defaultValue: true,
  );

  /// URL du backend FastAPI. `10.0.2.2` = la machine hôte vue depuis
  /// l'émulateur Android. Sur un téléphone réel, mettre l'IP du PC
  /// (ex. `http://192.168.1.20:8000`) ou l'URL HTTPS déployée.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  /// Délai de connexion (cahier des charges : 15 s).
  static const Duration connectTimeout = Duration(seconds: 15);

  /// Délai de réponse des routes classiques.
  static const Duration receiveTimeout = Duration(seconds: 15);

  /// Délai des endpoints IA (cahier des charges : 30 s).
  static const Duration iaTimeout = Duration(seconds: 30);
}
