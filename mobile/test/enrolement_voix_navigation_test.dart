import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_attendance/core/models/models.dart';
import 'package:smart_attendance/features/admin/application/admin_providers.dart';
import 'package:smart_attendance/features/admin/presentation/enrolement_list_screen.dart';

void main() {
  testWidgets('la liste conserve seulement l’enrôlement facial', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/admin/enrolement',
      routes: [
        GoRoute(
          path: '/admin/enrolement',
          builder: (context, state) => const EnrolementListScreen(),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          etudiantsProvider.overrideWith(
            (ref) async => const [
              Etudiant(
                id: 'e-voix-1',
                prenom: 'Yasmine',
                nom: 'El Idrissi',
                matricule: 'SIT24-001',
                groupe: 'SIT2 – G1',
                avatarIndex: 0,
              ),
            ],
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Voix'), findsNothing);
    expect(find.text('À enrôler'), findsOneWidget);
    expect(find.byIcon(Icons.mic), findsNothing);
    router.dispose();
  });
}
