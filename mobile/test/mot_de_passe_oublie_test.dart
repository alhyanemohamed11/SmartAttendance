import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/features/auth/application/auth_controller.dart';
import 'package:smart_attendance/features/auth/data/auth_repository.dart';
import 'package:smart_attendance/features/auth/data/fake_auth_repository.dart';
import 'package:smart_attendance/features/auth/data/firebase_auth_service.dart';
import 'package:smart_attendance/features/auth/presentation/mot_de_passe_oublie_sheet.dart';

/// « Mot de passe oublié » : lien de réinitialisation envoyé par Firebase.

class _Repo extends FakeAuthRepository {
  _Repo({this.erreur});

  final Object? erreur;
  final demandes = <String>[];

  @override
  Future<void> demanderReinitialisationMotDePasse(String email) async {
    demandes.add(email);
    if (erreur != null) throw erreur!;
  }
}

Widget _app(AuthRepository repo, {String email = ''}) => ProviderScope(
  overrides: [authRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: MotDePasseOublieSheet(emailInitial: email),
      ),
    ),
  ),
);

void main() {
  group('FirebaseAuthService.mapResetError', () {
    AuthException code(String c) =>
        FirebaseAuthService.mapResetError(FirebaseAuthException(code: c));

    test('erreurs traduites', () {
      expect(code('invalid-email').code, 'email_invalide');
      expect(code('missing-email').code, 'email_invalide');
      expect(code('too-many-requests').code, 'trop_de_tentatives');
      expect(code('network-request-failed').code, 'reseau_indisponible');
      expect(code('internal-error').code, 'envoi_impossible');
    });
  });

  group('FakeAuthRepository', () {
    test('email invalide refusé, email valide accepté', () async {
      final repo = FakeAuthRepository();
      await expectLater(
        repo.demanderReinitialisationMotDePasse('pas-un-email'),
        throwsA(isA<AuthException>()),
      );
      await repo.demanderReinitialisationMotDePasse('etu@gmail.com');
    });
  });

  group('MotDePasseOublieSheet', () {
    testWidgets('email pré-rempli, envoi puis message neutre', (tester) async {
      final repo = _Repo();
      await tester.pumpWidget(_app(repo, email: ' etu@gmail.com '));
      expect(find.text('etu@gmail.com'), findsOneWidget);

      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();

      expect(repo.demandes, ['etu@gmail.com']);
      expect(find.text('Vérifiez votre boîte mail'), findsOneWidget);
      expect(find.textContaining('Si un compte existe'), findsOneWidget);
    });

    testWidgets('email invalide : rien n’est envoyé', (tester) async {
      final repo = _Repo();
      await tester.pumpWidget(_app(repo, email: 'abc'));
      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();

      expect(repo.demandes, isEmpty);
      expect(find.text('Adresse email invalide.'), findsOneWidget);
    });

    testWidgets('erreur Firebase affichée, on peut réessayer', (tester) async {
      final repo = _Repo(
        erreur: const AuthException(
          'Trop de demandes. Réessayez dans quelques minutes.',
          code: 'trop_de_tentatives',
        ),
      );
      await tester.pumpWidget(_app(repo, email: 'etu@gmail.com'));
      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();

      expect(
        find.text('Trop de demandes. Réessayez dans quelques minutes.'),
        findsOneWidget,
      );
      expect(find.text('Envoyer le lien'), findsOneWidget);
    });
  });
}
