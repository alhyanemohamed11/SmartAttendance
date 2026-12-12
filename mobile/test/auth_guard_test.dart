import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/models/models.dart';
import 'package:smart_attendance/core/router/auth_guard.dart';
import 'package:smart_attendance/features/auth/application/auth_controller.dart';

void main() {
  group('authRedirect', () {
    test('session inconnue : tout passe par le splash', () {
      expect(
        authRedirect(
          status: AuthStatus.unknown,
          role: null,
          location: '/splash',
        ),
        isNull,
      );
      expect(
        authRedirect(status: AuthStatus.unknown, role: null, location: '/prof'),
        '/splash',
      );
    });

    test('non connecté : uniquement /login', () {
      expect(
        authRedirect(
          status: AuthStatus.unauthenticated,
          role: null,
          location: '/login',
        ),
        isNull,
      );
      expect(
        authRedirect(
          status: AuthStatus.unauthenticated,
          role: null,
          location: '/admin',
        ),
        '/login',
      );
      expect(
        authRedirect(
          status: AuthStatus.unauthenticated,
          role: null,
          location: '/splash',
        ),
        '/login',
      );
    });

    test('connecté : splash et login renvoient vers son espace', () {
      expect(
        authRedirect(
          status: AuthStatus.authenticated,
          role: Role.etudiant,
          location: '/splash',
        ),
        '/etudiant',
      );
      expect(
        authRedirect(
          status: AuthStatus.authenticated,
          role: Role.professeur,
          location: '/login',
        ),
        '/prof',
      );
    });

    test(
      'un étudiant ne peut pas ouvrir /admin ni /prof en changeant l\'URL',
      () {
        expect(
          authRedirect(
            status: AuthStatus.authenticated,
            role: Role.etudiant,
            location: '/admin',
          ),
          '/etudiant',
        );
        expect(
          authRedirect(
            status: AuthStatus.authenticated,
            role: Role.etudiant,
            location: '/prof/seances',
          ),
          '/etudiant',
        );
        expect(
          authRedirect(
            status: AuthStatus.authenticated,
            role: Role.etudiant,
            location: '/admin/utilisateurs',
          ),
          '/etudiant',
        );
      },
    );

    test('un professeur ne peut pas ouvrir /admin', () {
      expect(
        authRedirect(
          status: AuthStatus.authenticated,
          role: Role.professeur,
          location: '/admin',
        ),
        '/prof',
      );
    });

    test('chaque rôle garde l\'accès à son espace et à ses sous-routes', () {
      expect(
        authRedirect(
          status: AuthStatus.authenticated,
          role: Role.admin,
          location: '/admin',
        ),
        isNull,
      );
      expect(
        authRedirect(
          status: AuthStatus.authenticated,
          role: Role.admin,
          location: '/admin/reclamations/r1',
        ),
        isNull,
      );
      expect(
        authRedirect(
          status: AuthStatus.authenticated,
          role: Role.professeur,
          location: '/prof/appel/s1/mode',
        ),
        isNull,
      );
      expect(
        authRedirect(
          status: AuthStatus.authenticated,
          role: Role.etudiant,
          location: '/etudiant/absences/a1',
        ),
        isNull,
      );
    });

    test('un préfixe voisin n\'est pas un faux positif (/profil ≠ /prof)', () {
      expect(
        authRedirect(
          status: AuthStatus.authenticated,
          role: Role.professeur,
          location: '/profil',
        ),
        '/prof',
      );
    });
  });
}
