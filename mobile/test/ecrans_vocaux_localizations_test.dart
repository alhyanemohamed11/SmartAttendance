import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_attendance/app.dart';
import 'package:smart_attendance/core/router/app_router.dart';
import 'package:smart_attendance/features/admin/application/admin_providers.dart';
import 'package:smart_attendance/features/admin/presentation/enrolement_voix_screen.dart';
import 'package:smart_attendance/features/prof/presentation/appel_voix_screen.dart';

void main() {
  testWidgets('les écrans vocaux s’ouvrent dans SmartAttendanceApp', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/admin/enrolement-voix/e-1',
      routes: [
        GoRoute(
          path: '/admin/enrolement-voix/:id',
          builder: (context, state) =>
              EnrolementVoixScreen(etudiantId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/prof/appel/:id/voix',
          builder: (context, state) =>
              AppelVoixScreen(seanceId: state.pathParameters['id']!),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          routerProvider.overrideWithValue(router),
          etudiantsProvider.overrideWith((ref) async => const []),
        ],
        child: const SmartAttendanceApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Enrôlement vocal'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect(find.text('Enregistrer'), findsOneWidget);
    expect(tester.takeException(), isNull);

    router.go('/prof/appel/s-1/voix');
    await tester.pumpAndSettle();
    expect(find.text('Appel vocal'), findsOneWidget);
    expect(tester.takeException(), isNull);

    router.dispose();
  });
}
