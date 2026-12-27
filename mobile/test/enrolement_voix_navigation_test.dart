import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_attendance/core/models/models.dart';
import 'package:smart_attendance/features/admin/application/admin_providers.dart';
import 'package:smart_attendance/features/admin/presentation/enrolement_list_screen.dart';

void main() {
  testWidgets('l’action Voix ouvre l’enrôlement vocal de l’étudiant', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/admin/enrolement',
      routes: [
        GoRoute(
          path: '/admin/enrolement',
          builder: (context, state) => const EnrolementListScreen(),
        ),
        GoRoute(
          path: '/admin/enrolement-voix/:id',
          builder: (context, state) => Scaffold(
            appBar: AppBar(title: const Text('Enrôlement vocal')),
            body: Text('Étudiant ${state.pathParameters['id']}'),
          ),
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

    expect(find.text('Voix'), findsOneWidget);
    expect(find.text('À enrôler'), findsNWidgets(2));
    expect(find.byIcon(Icons.mic), findsOneWidget);
    await tester.tap(find.text('Voix'));
    await tester.pumpAndSettle();

    expect(find.text('Enrôlement vocal'), findsOneWidget);
    expect(find.text('Étudiant e-voix-1'), findsOneWidget);
    router.dispose();
  });
}
