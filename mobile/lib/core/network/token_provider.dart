import 'package:firebase_auth/firebase_auth.dart';

import '../storage/secure_store.dart';

/// Fournit l'ID token envoyé en `Authorization: Bearer`.
abstract class TokenProvider {
  /// Renvoie un jeton valide, ou `null` si personne n'est connecté.
  /// [forceRefresh] demande un nouveau jeton à Firebase (après un 401).
  Future<String?> getToken({bool forceRefresh = false});

  /// Oublie le jeton mis en cache (déconnexion).
  Future<void> clear();
}

/// Implémentation réelle : Firebase Authentication.
/// Le SDK met le jeton en cache et le renouvelle avant expiration.
class FirebaseTokenProvider implements TokenProvider {
  FirebaseTokenProvider(this._store, [FirebaseAuth? auth]) : _auth = auth;

  final SecureStore _store;
  final FirebaseAuth? _auth;

  FirebaseAuth get _firebaseAuth => _auth ?? FirebaseAuth.instance;

  @override
  Future<String?> getToken({bool forceRefresh = false}) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return null;
    final token = await user.getIdToken(forceRefresh);
    if (token != null) {
      await _store.writeIdToken(token);
    }
    return token;
  }

  @override
  Future<void> clear() => _store.clearSession();
}

/// Mode `USE_MOCK=true` : pas de Firebase, jeton factice.
class MockTokenProvider implements TokenProvider {
  const MockTokenProvider();

  @override
  Future<String?> getToken({bool forceRefresh = false}) async => 'mock-token';

  @override
  Future<void> clear() async {}
}
