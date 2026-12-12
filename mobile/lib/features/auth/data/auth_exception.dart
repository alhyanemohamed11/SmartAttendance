/// Échec d'authentification, prêt à être affiché à l'utilisateur.
///
/// [message] est en français ; [code] est un code machine stable
/// (`identifiants_invalides`, `compte_desactive`, `token_expire`…).
class AuthException implements Exception {
  const AuthException(this.message, {this.code = 'auth_erreur'});

  final String message;
  final String code;

  @override
  String toString() => 'AuthException($code): $message';
}
