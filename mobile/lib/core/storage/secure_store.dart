import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stockage chiffré (Keystore Android) via `flutter_secure_storage`.
///
/// Contient uniquement : le dernier email saisi (confort de connexion) et
/// le dernier jeton Firebase obtenu. Jamais de mot de passe.
class SecureStore {
  SecureStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _kLastEmail = 'last_email';
  static const _kIdToken = 'id_token';

  Future<String?> readLastEmail() => _safeRead(_kLastEmail);
  Future<void> writeLastEmail(String email) => _safeWrite(_kLastEmail, email);

  Future<String?> readIdToken() => _safeRead(_kIdToken);
  Future<void> writeIdToken(String token) => _safeWrite(_kIdToken, token);

  /// Déconnexion : supprime le jeton (l'email mémorisé est conservé).
  Future<void> clearSession() async {
    try {
      await _storage.delete(key: _kIdToken);
    } catch (_) {
      // Le stockage sécurisé peut échouer (clé Keystore invalidée) : sans gravité.
    }
  }

  Future<String?> _safeRead(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _safeWrite(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } catch (_) {
      // Non bloquant : l'app fonctionne sans cache.
    }
  }
}
