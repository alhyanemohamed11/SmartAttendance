
import 'server_config.dart';

class AppConfig {
  const AppConfig._();

  // Mode réel par défaut.
  static const bool useMock = bool.fromEnvironment(
    'USE_MOCK',
    defaultValue: false,
  );

  // Adresse dynamique du serveur FastAPI.
  static String get apiBaseUrl => ServerConfig.baseUrl;

  // Délai de connexion.
  static const Duration connectTimeout =
      Duration(seconds: 15);

  // Délai des requêtes classiques.
  static const Duration receiveTimeout =
      Duration(seconds: 15);

  // Délai des requêtes IA.
  static const Duration iaTimeout =
      Duration(seconds: 30);
}
