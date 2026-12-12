import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/models/models.dart';
import '../../../core/providers.dart';
import '../../admin/application/admin_providers.dart';
import '../../admin/application/gestion_providers.dart';
import '../../etudiant/application/etudiant_providers.dart';
import '../../prof/application/appel_controller.dart';
import '../../prof/application/prof_providers.dart';
import '../data/api_auth_repository.dart';
import '../data/auth_exception.dart';
import '../data/auth_repository.dart';
import '../data/fake_auth_repository.dart';
import '../data/firebase_auth_service.dart';

/// État de la session.
enum AuthStatus {
  /// Au démarrage, avant la restauration de session (splash affiché).
  unknown,
  authenticated,
  unauthenticated,
}

final firebaseAuthServiceProvider = Provider<FirebaseAuthService>(
  (ref) => FirebaseAuthService(),
);

/// Mode `USE_MOCK=true` : authentification fictive isolée.
/// Sinon : Firebase Auth + `POST /api/session`.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (AppConfig.useMock) return FakeAuthRepository();
  return ApiAuthRepository(
    firebase: ref.watch(firebaseAuthServiceProvider),
    api: ref.watch(apiClientProvider),
    store: ref.watch(secureStoreProvider),
    tokenProvider: ref.watch(tokenSourceProvider),
  );
});

/// Session courante. C'est un [ChangeNotifier] pour que go_router puisse
/// réévaluer ses redirections (refreshListenable) à chaque changement.
class AuthController extends ChangeNotifier {
  AuthController(
    this._repo, {
    Stream<void>? sessionExpired,
    VoidCallback? onSignedOut,
  }) : _onSignedOut = onSignedOut {
    _expiredSub = sessionExpired?.listen((_) => expireSession());
  }

  final AuthRepository _repo;
  final VoidCallback? _onSignedOut;
  StreamSubscription<void>? _expiredSub;

  AuthStatus _status = AuthStatus.unknown;
  AppUser? _user;
  String? _sessionMessage;
  bool _restoring = false;
  bool _disposed = false;

  AuthStatus get status => _status;
  AppUser? get user => _user;
  bool get isLoggedIn => _user != null;

  /// Identifiant Firebase (UID) = identifiant du document `utilisateurs/{uid}`.
  String? get uid => _user?.id;

  Role? get role => _user?.role;

  /// ID token courant (renouvelé par Firebase si nécessaire).
  Future<String?> idToken({bool forceRefresh = false}) =>
      _repo.idToken(forceRefresh: forceRefresh);

  /// Message à afficher une fois sur l'écran de connexion (session expirée…).
  String? takeSessionMessage() {
    final m = _sessionMessage;
    _sessionMessage = null;
    return m;
  }

  /// Restaure la session au démarrage. [minDuration] garde le splash visible.
  Future<void> restore({Duration minDuration = Duration.zero}) async {
    if (_status != AuthStatus.unknown || _restoring) return;
    _restoring = true;
    AppUser? user;
    String? message;
    try {
      final results = await Future.wait<Object?>([
        _repo.restoreSession(),
        Future<void>.delayed(minDuration),
      ]);
      user = results.first as AppUser?;
    } on AuthException catch (e) {
      message = e.message;
    } catch (_) {
      message = 'Impossible de restaurer la session.';
    }
    _restoring = false;
    _user = user;
    _sessionMessage = message;
    _status = user == null
        ? AuthStatus.unauthenticated
        : AuthStatus.authenticated;
    _notify();
  }

  /// Connexion. Lève [AuthException] en cas d'échec (le statut ne change pas).
  /// [role] n'a d'effet qu'en mode fictif.
  Future<void> login({
    required String email,
    required String password,
    Role? role,
  }) async {
    final user = await _repo.login(
      email: email,
      password: password,
      role: role,
    );
    _user = user;
    _sessionMessage = null;
    _status = AuthStatus.authenticated;
    _notify();
  }

  /// Déconnexion complète : Firebase, session locale, état en mémoire.
  Future<void> logout() async {
    try {
      await _repo.logout();
    } catch (_) {
      // La déconnexion locale doit toujours aboutir.
    }
    _signedOut(message: null);
  }

  /// Session invalide côté serveur (401 persistant) : retour au login.
  Future<void> expireSession() async {
    if (_status != AuthStatus.authenticated) return;
    try {
      await _repo.logout();
    } catch (_) {}
    _signedOut(message: 'Votre session a expiré. Reconnectez-vous.');
  }

  void _signedOut({required String? message}) {
    _user = null;
    _sessionMessage = message;
    _status = AuthStatus.unauthenticated;
    _notify();
    _onSignedOut?.call();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _expiredSub?.cancel();
    super.dispose();
  }
}

/// Oublie toutes les données propres au compte connecté.
///
/// Appelé à chaque déconnexion (volontaire ou session expirée) : sans cela,
/// un autre compte connecté ensuite sur le même appareil verrait les séances,
/// absences ou statistiques du précédent. Les providers `autoDispose` sont
/// aussi invalidés au cas où un écran les garderait ouverts.
@visibleForTesting
void viderDonneesUtilisateur(void Function(ProviderOrFamily) invalider) {
  for (final p in <ProviderOrFamily>[
    // Professeur
    seancesDuJourProvider,
    historiqueProvider,
    seancesParDateProvider,
    seanceProvider,
    appelProvider,
    validationsProvider,
    appelControllerProvider,
    // Étudiant
    accueilEtudiantProvider,
    mesAbsencesProvider,
    mesReclamationsProvider,
    mesNotificationsProvider,
    // Administrateur
    dashboardProvider,
    comptesProvider,
    etudiantsProvider,
    reclamationsListeProvider,
    journalProvider,
    parametresProvider,
    enrolesSessionProvider,
    filieresProvider,
    groupesProvider,
    modulesProvider,
    affectationsProvider,
    professeursProvider,
    seancesAdminProvider,
  ]) {
    invalider(p);
  }
}

final authControllerProvider = Provider<AuthController>((ref) {
  final controller = AuthController(
    ref.watch(authRepositoryProvider),
    sessionExpired: ref.watch(apiClientProvider).onSessionExpired,
    onSignedOut: () => viderDonneesUtilisateur(ref.invalidate),
  );
  ref.onDispose(controller.dispose);
  return controller;
});
