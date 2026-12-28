import '../../../core/mock/mock_data.dart';
import '../../../core/models/models.dart';
import 'auth_exception.dart';
import 'auth_repository.dart';

/// Authentification FICTIVE, utilisée uniquement avec `USE_MOCK=true`.
///
/// Elle n'authentifie personne : tout email valide avec un mot de passe de
/// 4 caractères ou plus est accepté. Ne jamais l'utiliser en production.
class FakeAuthRepository implements AuthRepository {
  @override
  Future<AppUser> login({
    required String email,
    required String password,
    Role? role,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!email.contains('@') || password.length < 4) {
      throw const AuthException(
        'Email ou mot de passe incorrect',
        code: 'identifiants_invalides',
      );
    }
    return MockData.userFor(role ?? Role.professeur);
  }

  /// Pas de session persistante en mode fictif : on repart du login.
  @override
  Future<AppUser?> restoreSession() async => null;

  @override
  Future<void> logout() async {}

  @override
  Future<String?> idToken({bool forceRefresh = false}) async => 'mock-token';

  /// Mode fictif : aucun email n'est envoyé.
  @override
  Future<void> demanderReinitialisationMotDePasse(String email) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!email.contains('@')) {
      throw const AuthException(
        'Adresse email invalide.',
        code: 'email_invalide',
      );
    }
  }
}
