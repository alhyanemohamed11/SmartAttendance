import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'auth_exception.dart';

/// Seul point d'accès à Firebase Authentication côté Flutter.
///
/// - Le mot de passe n'est jamais stocké : il est transmis à Firebase
///   puis oublié.
/// - `FirebaseAuth.instance` n'est lu qu'à l'usage (paresseux), pour que
///   le mode `USE_MOCK=true` fonctionne sans Firebase initialisé.
class FirebaseAuthService {
  FirebaseAuthService([FirebaseAuth? auth]) : _auth = auth;

  final FirebaseAuth? _auth;

  FirebaseAuth get _firebaseAuth => _auth ?? FirebaseAuth.instance;

  /// Utilisateur Firebase courant, `null` si personne n'est connecté.
  User? get currentUser => _firebaseAuth.currentUser;

  /// Émet à chaque connexion, déconnexion ou changement de jeton.
  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  /// Utilisateur persistant restauré au démarrage.
  ///
  /// Renvoie tout de suite `currentUser` s'il est connu, sinon attend le
  /// premier état émis par Firebase (au plus [timeout]).
  Future<User?> waitForInitialUser({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final current = _firebaseAuth.currentUser;
    if (current != null) return current;
    return _firebaseAuth
        .authStateChanges()
        .first
        .timeout(timeout, onTimeout: () => null);
  }

  /// Connexion email + mot de passe. Lève [AuthException] en cas d'échec.
  Future<User> signIn({required String email, required String password}) async {
    try {
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException(
          'Connexion impossible. Réessayez.',
          code: 'connexion_impossible',
        );
      }
      return user;
    } on FirebaseAuthException catch (e) {
      throw mapError(e);
    }
  }

  /// ID token de l'utilisateur courant (Bearer pour FastAPI).
  /// [forceRefresh] demande un nouveau jeton à Firebase.
  Future<String> getIdToken({bool forceRefresh = false}) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw const AuthException(
        'Session expirée. Reconnectez-vous.',
        code: 'non_connecte',
      );
    }
    try {
      final token = await user.getIdToken(forceRefresh);
      if (token == null) {
        throw const AuthException(
          'Session expirée. Reconnectez-vous.',
          code: 'token_indisponible',
        );
      }
      return token;
    } on FirebaseAuthException catch (e) {
      throw mapError(e);
    }
  }

  /// Déconnexion Firebase.
  Future<void> signOut() => _firebaseAuth.signOut();

  /// Traduit une [FirebaseAuthException] en [AuthException].
  ///
  /// « Compte inexistant » et « mauvais mot de passe » donnent le même
  /// message : on ne révèle pas si un email possède un compte.
  @visibleForTesting
  static AuthException mapError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return const AuthException(
          'Adresse email invalide.',
          code: 'email_invalide',
        );
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return const AuthException(
          'Email ou mot de passe incorrect.',
          code: 'identifiants_invalides',
        );
      case 'user-disabled':
        return const AuthException(
          'Ce compte est désactivé. Contactez l\u2019administration.',
          code: 'compte_desactive',
        );
      case 'too-many-requests':
        return const AuthException(
          'Trop de tentatives. Réessayez dans quelques minutes.',
          code: 'trop_de_tentatives',
        );
      case 'network-request-failed':
        return const AuthException(
          'Pas de connexion. Vérifiez votre réseau.',
          code: 'reseau_indisponible',
        );
      case 'user-token-expired':
      case 'requires-recent-login':
        return const AuthException(
          'Session expirée. Reconnectez-vous.',
          code: 'session_expiree',
        );
      case 'operation-not-allowed':
        return const AuthException(
          'La connexion par email n\u2019est pas activée pour ce projet.',
          code: 'connexion_non_autorisee',
        );
      default:
        return const AuthException(
          'Connexion impossible. Réessayez.',
          code: 'erreur_inconnue',
        );
    }
  }
}
