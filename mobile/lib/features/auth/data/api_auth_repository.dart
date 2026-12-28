import '../../../core/models/models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/token_provider.dart';
import '../../../core/storage/secure_store.dart';
import 'auth_exception.dart';
import 'auth_repository.dart';
import 'firebase_auth_service.dart';

/// Authentification réelle : Firebase Authentication + session FastAPI.
///
/// Connexion :
///   1. Firebase vérifie email / mot de passe.
///   2. On récupère l'ID token (envoyé en `Authorization: Bearer` par
///      `AuthInterceptor`).
///   3. `POST /api/session` vérifie le jeton côté serveur et renvoie le
///      profil (`UtilisateurOut`) : le rôle vient de là, jamais du client.
///
/// Démarrage : `GET /api/me` restaure le profil si Firebase a gardé la
/// session. L'autorisation réelle reste vérifiée par FastAPI à chaque appel.
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({
    required FirebaseAuthService firebase,
    required ApiClient api,
    required SecureStore store,
    required TokenProvider tokenProvider,
  }) : _firebase = firebase,
       _api = api,
       _store = store,
       _tokenProvider = tokenProvider;

  final FirebaseAuthService _firebase;
  final ApiClient _api;
  final SecureStore _store;
  final TokenProvider _tokenProvider;

  @override
  Future<AppUser> login({
    required String email,
    required String password,
    Role? role,
  }) async {
    try {
      await _firebase.signIn(email: email, password: password);
      await _firebase.getIdToken(forceRefresh: true);
      final json = await _api.post('/api/session');
      final user = _parseUser(json);
      if (!user.actif) {
        throw const AuthException(
          'Ce compte est désactivé. Contactez l\u2019administration.',
          code: 'compte_desactive',
        );
      }
      await _store.writeLastEmail(email.trim());
      return user;
    } on ApiException catch (e) {
      // Pas de demi-session : si l'API refuse, on se déconnecte de Firebase.
      await _safeLogout();
      throw AuthException(e.message, code: e.code);
    } on AuthException {
      await _safeLogout();
      rethrow;
    }
  }

  @override
  Future<AppUser?> restoreSession() async {
    final fbUser = await _firebase.waitForInitialUser();
    if (fbUser == null) return null;
    try {
      final json = await _api.get('/api/me');
      final user = _parseUser(json);
      if (!user.actif) {
        await _safeLogout();
        throw const AuthException(
          'Ce compte est désactivé. Contactez l\u2019administration.',
          code: 'compte_desactive',
        );
      }
      return user;
    } on ApiException catch (e) {
      // Jeton refusé, compte désactivé ou profil absent : session invalide.
      if (e.isUnauthorized || e.statusCode == 403) {
        await _safeLogout();
      }
      // Réseau / serveur : on garde la session Firebase pour réessayer.
      throw AuthException(e.message, code: e.code);
    }
  }

  @override
  Future<void> logout() => _safeLogout();

  /// Lien envoyé par Firebase Authentication (pas d'appel à FastAPI).
  @override
  Future<void> demanderReinitialisationMotDePasse(String email) =>
      _firebase.sendPasswordReset(email);

  @override
  Future<String?> idToken({bool forceRefresh = false}) =>
      _tokenProvider.getToken(forceRefresh: forceRefresh);

  /// Déconnexion Firebase + suppression des données de session locales.
  /// Ne lève jamais : la déconnexion locale doit toujours aboutir.
  Future<void> _safeLogout() async {
    try {
      await _firebase.signOut();
    } catch (_) {}
    try {
      await _tokenProvider.clear();
    } catch (_) {}
  }

  AppUser _parseUser(dynamic json) {
    if (json is! Map) {
      throw const AuthException(
        'Réponse du serveur invalide.',
        code: 'reponse_invalide',
      );
    }
    try {
      return AppUser.fromJson(Map<String, dynamic>.from(json));
    } catch (_) {
      // Champ manquant ou rôle inconnu : on refuse (jamais de rôle par défaut).
      throw const AuthException(
        'Profil utilisateur invalide. Contactez l\u2019administration.',
        code: 'profil_invalide',
      );
    }
  }
}
