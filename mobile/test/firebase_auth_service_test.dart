import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/features/auth/data/auth_exception.dart';
import 'package:smart_attendance/features/auth/data/firebase_auth_service.dart';

AuthException _map(String code) =>
    FirebaseAuthService.mapError(FirebaseAuthException(code: code));

void main() {
  group('FirebaseAuthService.mapError', () {
    test(
      'identifiants incorrects : un seul message, sans révéler le compte',
      () {
        for (final code in [
          'user-not-found',
          'wrong-password',
          'invalid-credential',
          'invalid-login-credentials',
        ]) {
          expect(_map(code).code, 'identifiants_invalides', reason: code);
        }
      },
    );

    test('compte désactivé', () {
      expect(_map('user-disabled').code, 'compte_desactive');
    });

    test('réseau indisponible', () {
      expect(_map('network-request-failed').code, 'reseau_indisponible');
    });

    test('trop de tentatives', () {
      expect(_map('too-many-requests').code, 'trop_de_tentatives');
    });

    test('code inconnu : message générique', () {
      final f = _map('quelque-chose-de-nouveau');
      expect(f.code, 'erreur_inconnue');
      expect(f.message, isNotEmpty);
    });
  });
}
