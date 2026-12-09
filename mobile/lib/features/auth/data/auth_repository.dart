import '../../../core/mock/mock_data.dart';
import '../../../core/models/models.dart';

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;
}

/// Contrat d'authentification. En semaine 2 : POST /api/login (JWT),
/// jeton stocké avec flutter_secure_storage.
abstract class AuthRepository {
  Future<AppUser> login({required String email, required String password, required Role role});
}

class FakeAuthRepository implements AuthRepository {
  @override
  Future<AppUser> login({required String email, required String password, required Role role}) async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!email.contains('@') || password.length < 4) {
      throw const AuthException('Email ou mot de passe incorrect');
    }
    return MockData.userFor(role);
  }
}
