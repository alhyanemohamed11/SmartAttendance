import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_attendance/core/models/models.dart';
import 'package:smart_attendance/features/admin/application/admin_providers.dart';
import 'package:smart_attendance/features/admin/presentation/admin_users_screen.dart';

void main() {
  testWidgets(
    'un étudiant actif ne propose plus d’enrôlement vocal',
    (tester) async {
      final router = GoRouter(
        initialLocation: '/admin/utilisateurs',
        routes: [
          GoRoute(
            path: '/admin/utilisateurs',
            builder: (_, __) => const AdminUsersScreen(),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            comptesProvider.overrideWith(
              (ref) async => const [
                AppUser(
                  id: 'e-face',
                  prenom: 'Yasmine',
                  nom: 'El Idrissi',
                  email: 'yasmine@example.test',
                  role: Role.etudiant,
                  actif: true,
                  enroleVoix: false,
                ),
              ],
            ),
            etudiantsProvider.overrideWith(
              (ref) async => const [
                Etudiant(
                  id: 'e-face',
                  prenom: 'Yasmine',
                  nom: 'El Idrissi',
                  matricule: 'SIT24-001',
                  groupe: 'SIT2 – G1',
                  avatarIndex: 0,
                  enroleVisage: true,
                  enroleVoix: false,
                ),
              ],
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Voix · à enrôler'), findsNothing);
      expect(find.text('Enrôlé'), findsOneWidget);
      router.dispose();
    },
  );
}
