import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../data/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) => FakeAuthRepository());

/// Session courante. C'est un [ChangeNotifier] pour que go_router puisse
/// réévaluer ses redirections (refreshListenable) à la connexion/déconnexion.
class AuthController extends ChangeNotifier {
  AuthController(this._repo);

  final AuthRepository _repo;
  AppUser? _user;

  AppUser? get user => _user;
  bool get isLoggedIn => _user != null;

  Future<void> login({required String email, required String password, required Role role}) async {
    _user = await _repo.login(email: email, password: password, role: role);
    notifyListeners();
  }

  void logout() {
    _user = null;
    notifyListeners();
  }
}

final authControllerProvider = Provider<AuthController>((ref) {
  final controller = AuthController(ref.watch(authRepositoryProvider));
  ref.onDispose(controller.dispose);
  return controller;
});
