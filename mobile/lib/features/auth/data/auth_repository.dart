import '../../../core/models/models.dart';

export 'auth_exception.dart';

/// Contrat d'authentification.
///
/// - Mode réel : `ApiAuthRepository` (Firebase Auth + `POST /api/session`).
/// - Mode `USE_MOCK=true` : `FakeAuthRepository` (données fictives).
abstract class AuthRepository {
  /// Connecte l'utilisateur et renvoie son profil.
  ///
  /// [role] n'est utilisé que par le mode fictif (sélecteur de démo) : en
  /// mode réel, le rôle vient toujours du profil renvoyé par le serveur.
  Future<AppUser> login({
    required String email,
    required String password,
    Role? role,
  });

  /// Restaure la session au démarrage.
  ///
  /// Renvoie `null` si personne n'est connecté, le profil sinon. Lève
  /// `AuthException` si la session est refusée ou le serveur injoignable.
  Future<AppUser?> restoreSession();

  /// Déconnexion complète (Firebase + données locales).
  Future<void> logout();

  /// ID token courant, `null` si personne n'est connecté.
  Future<String?> idToken({bool forceRefresh = false});

  /// « Mot de passe oublié » : envoie un lien de réinitialisation à
  /// [email]. Ne révèle pas si l'adresse possède un compte. Lève
  /// `AuthException` (email invalide, réseau, trop de demandes).
  Future<void> demanderReinitialisationMotDePasse(String email);
}
