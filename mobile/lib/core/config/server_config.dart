
import 'package:shared_preferences/shared_preferences.dart';

class ServerConfig {
  ServerConfig._();

  static const String _key = 'server_url';

  static const String defaultUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  static String _baseUrl = defaultUrl;

  static String get baseUrl => _baseUrl;

  // Charger l'adresse enregistrée au démarrage.
  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();

    _baseUrl = prefs.getString(_key) ?? defaultUrl;
  }

  // Enregistrer la nouvelle adresse.
  static Future<void> save(String url) async {
    final prefs = await SharedPreferences.getInstance();

    final saved = await prefs.setString(_key, url);

    if (!saved) {
      throw StateError('Impossible de sauvegarder le serveur.');
    }

    _baseUrl = url;
  }
}
