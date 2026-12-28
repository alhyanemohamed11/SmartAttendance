import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/models/models.dart';
import 'package:smart_attendance/features/auth/application/auth_controller.dart';
import 'package:smart_attendance/features/auth/data/auth_repository.dart';

const _prof = AppUser(
  id: 'uid-prof',
  prenom: 'Karim',
  nom: 'Benjelloun',
  email: 'k.benjelloun@fstg.ac.ma',
  role: Role.professeur,
);

class _FakeRepo implements AuthRepository {
  _FakeRepo({
    this.restored,
    this.loginResult,
    this.loginError,
    this.restoreError,
  });

  AppUser? restored;
  AppUser? loginResult;
  Object? loginError;
  Object? restoreError;
  int logoutCalls = 0;

  @override
  Future<AppUser> login({
    required String email,
    required String password,
    Role? role,
  }) async {
    if (loginError != null) throw loginError!;
    return loginResult!;
  }

  @override
  Future<AppUser?> restoreSession() async {
    if (restoreError != null) throw restoreError!;
    return restored;
  }

  @override
  Future<void> logout() async => logoutCalls++;

  @override
  Future<String?> idToken({bool forceRefresh = false}) async => 'token';

  @override
  Future<void> demanderReinitialisationMotDePasse(String email) async {}
}

void main() {
  group('AuthController', () {
    test('état initial : inconnu', () {
      final c = AuthController(_FakeRepo());
      expect(c.status, AuthStatus.unknown);
      expect(c.user, isNull);
    });

    test('restore sans session : non authentifié', () async {
      final c = AuthController(_FakeRepo());
      await c.restore();
      expect(c.status, AuthStatus.unauthenticated);
      expect(c.isLoggedIn, isFalse);
    });

    test(
      'restore avec session : authentifié, rôle et uid disponibles',
      () async {
        final c = AuthController(_FakeRepo(restored: _prof));
        await c.restore();
        expect(c.status, AuthStatus.authenticated);
        expect(c.role, Role.professeur);
        expect(c.uid, 'uid-prof');
      },
    );

    test(
      'restore refusé : non authentifié avec un message affiché une seule fois',
      () async {
        final c = AuthController(
          _FakeRepo(
            restoreError: const AuthException(
              'Compte désactivé.',
              code: 'compte_desactive',
            ),
          ),
        );
        await c.restore();
        expect(c.status, AuthStatus.unauthenticated);
        expect(c.takeSessionMessage(), 'Compte désactivé.');
        expect(c.takeSessionMessage(), isNull);
      },
    );

    test('login réussi : authentifié', () async {
      final c = AuthController(_FakeRepo(loginResult: _prof));
      await c.restore();
      await c.login(email: 'a@b.ma', password: 'x');
      expect(c.status, AuthStatus.authenticated);
      expect(c.user?.id, 'uid-prof');
    });

    test(
      'login refusé : lève AuthException et reste non authentifié',
      () async {
        final c = AuthController(
          _FakeRepo(
            loginError: const AuthException('Email ou mot de passe incorrect.'),
          ),
        );
        await c.restore();
        await expectLater(
          c.login(email: 'a@b.ma', password: 'x'),
          throwsA(isA<AuthException>()),
        );
        expect(c.status, AuthStatus.unauthenticated);
        expect(c.user, isNull);
      },
    );

    test(
      'logout : vide la session, appelle le dépôt et le hook de nettoyage',
      () async {
        final repo = _FakeRepo(restored: _prof);
        var cleaned = 0;
        final c = AuthController(repo, onSignedOut: () => cleaned++);
        await c.restore();
        await c.logout();
        expect(c.status, AuthStatus.unauthenticated);
        expect(c.user, isNull);
        expect(repo.logoutCalls, 1);
        expect(cleaned, 1);
      },
    );

    test('expiration de session : déconnecte et laisse un message', () async {
      final expired = StreamController<void>.broadcast();
      final repo = _FakeRepo(restored: _prof);
      final c = AuthController(repo, sessionExpired: expired.stream);
      await c.restore();

      expired.add(null);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(c.status, AuthStatus.unauthenticated);
      expect(repo.logoutCalls, 1);
      expect(c.takeSessionMessage(), contains('expiré'));
      await expired.close();
    });

    test(
      'un 401 pendant la connexion ne déclenche pas d\'expiration',
      () async {
        final expired = StreamController<void>.broadcast();
        final repo = _FakeRepo();
        final c = AuthController(repo, sessionExpired: expired.stream);
        await c.restore(); // non authentifié

        expired.add(null);
        await Future<void>.delayed(const Duration(milliseconds: 10));

        expect(repo.logoutCalls, 0);
        expect(c.takeSessionMessage(), isNull);
        await expired.close();
      },
    );
  });
}
