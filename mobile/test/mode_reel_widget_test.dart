import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/mock/mock_data.dart';
import 'package:smart_attendance/core/models/models.dart';
import 'package:smart_attendance/core/router/role_shell.dart';
import 'package:smart_attendance/core/widgets/pill_nav_bar.dart';
import 'package:smart_attendance/features/admin/application/admin_providers.dart';
import 'package:smart_attendance/features/admin/data/api_admin_repository.dart';
import 'package:smart_attendance/features/admin/presentation/parametres_screen.dart';
import 'package:smart_attendance/features/auth/application/auth_controller.dart';
import 'package:smart_attendance/features/auth/data/fake_auth_repository.dart';
import 'package:smart_attendance/features/prof/application/prof_providers.dart';
import 'package:smart_attendance/features/prof/data/prof_repository.dart';

import 'support/fake_server.dart';

/// Tests d'écran branchés sur les repositories API (mode `USE_MOCK=false`),
/// avec un faux serveur HTTP : ils vérifient que les écrans n'utilisent plus
/// aucune méthode réservée à la maquette.

Map<String, dynamic> _reclamation(String statut) => {
  'id': 'a1',
  'absence_id': 'a1',
  'etudiant': {
    'id': 'e1',
    'prenom': 'Yasmine',
    'nom': 'El Idrissi',
    'matricule': 'SIT24-001',
    'groupe': 'SIT2 – G1',
    'avatar_index': 0,
  },
  'module': 'Cryptographie',
  'date_absence': '2026-12-05T10:30:00Z',
  'motif': 'erreur_reconnaissance',
  'description': '…',
  'cree_le': '2026-12-06T09:00:00Z',
  'statut': statut,
  'reponse': null,
  'justificatif': null,
  'mode': 'visage',
  'distance': 1.18,
};

const Map<String, dynamic> _parametres = {
  'seuil_bas': 0.85,
  'seuil_haut': 1.05,
  'voix_seuil_present': 0.75,
  'voix_seuil_verifier': 0.55,
  'poids_visage': 0.6,
  'poids_voix': 0.4,
  'seuil_absences': 4,
};

Widget _app(FauxServeur serveur, Widget home) => ProviderScope(
  overrides: [
    adminRepositoryProvider.overrideWithValue(
      ApiAdminRepository(clientPour(serveur)),
    ),
  ],
  child: MaterialApp(home: home),
);

Set<int> _badges(WidgetTester tester) =>
    tester.widget<PillNavBar>(find.byType(PillNavBar)).badges;

/// Repository fictif qui compte les chargements des séances du jour.
class _ProfCompteur extends FakeProfRepository {
  _ProfCompteur() : super(latence: Duration.zero);

  int chargements = 0;

  @override
  Future<List<Seance>> seancesDuJour() {
    chargements++;
    return super.seancesDuJour();
  }
}

void main() {
  group('Coquille administrateur (API)', () {
    testWidgets('affiche le badge si une réclamation est en attente', (
      tester,
    ) async {
      final serveur = FauxServeur({
        'GET /api/reclamations': Reponse(200, [_reclamation('en_attente')]),
      });
      await tester.pumpWidget(
        _app(
          serveur,
          const RoleShell(
            role: Role.admin,
            location: '/admin',
            child: SizedBox(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(_badges(tester), contains(3));
    });

    testWidgets('pas de badge ni de plantage si l’API échoue', (tester) async {
      final serveur = FauxServeur({
        'GET /api/reclamations': const Reponse(500, {
          'code': 'erreur_interne',
          'message': 'Erreur.',
        }),
      });
      await tester.pumpWidget(
        _app(
          serveur,
          const RoleShell(
            role: Role.admin,
            location: '/admin',
            child: SizedBox(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(_badges(tester), isNot(contains(3)));
    });
  });

  group('Paramètres IA (API)', () {
    testWidgets(
      'charge les seuils du serveur puis enregistre la modification',
      (tester) async {
        final enregistres = {
          ..._parametres,
          'seuil_bas': 0.90,
          'seuil_haut': 1.10,
        };
        // Map modifiable : après le PUT, le serveur renvoie les nouvelles
        // valeurs, comme le ferait FastAPI.
        final reponses = <String, Reponse>{
          'GET /api/parametres': const Reponse(200, _parametres),
          'PUT /api/parametres': Reponse(200, enregistres),
        };
        final serveur = FauxServeur(reponses);
        await tester.pumpWidget(_app(serveur, const ParametresScreen()));
        await tester.pumpAndSettle();

        // Valeurs du serveur, rien à enregistrer.
        expect(find.text('0.85'), findsOneWidget);
        expect(find.text('1.05'), findsOneWidget);
        final bouton = find.byKey(const Key('parametres-enregistrer'));
        await tester.ensureVisible(bouton);
        expect(tester.widget<ButtonStyleButton>(bouton).enabled, isFalse);

        // Réinitialiser → 0,90 / 1,10, le bouton devient actif.
        await tester.tap(find.text('Réinitialiser'));
        await tester.pumpAndSettle();
        expect(find.text('0.90'), findsOneWidget);
        expect(tester.widget<ButtonStyleButton>(bouton).enabled, isTrue);

        reponses['GET /api/parametres'] = Reponse(200, enregistres);
        await tester.ensureVisible(bouton);
        await tester.tap(bouton);
        await tester.pumpAndSettle();

        final put = serveur.requetes.firstWhere((r) => r.method == 'PUT');
        expect(put.path, '/api/parametres');
        expect((put.data as Map)['seuil_bas'], 0.90);
        expect((put.data as Map)['seuil_haut'], 1.10);
        expect((put.data as Map)['seuil_absences'], 4);
        expect(tester.widget<ButtonStyleButton>(bouton).enabled, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('affiche une erreur et permet de réessayer', (tester) async {
      final serveur = FauxServeur({
        'GET /api/parametres': const Reponse(403, {
          'code': 'acces_refuse',
          'message': 'Accès refusé.',
        }),
      });
      await tester.pumpWidget(_app(serveur, const ParametresScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Accès refusé.'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);
    });
  });

  test('la déconnexion oublie les données du compte précédent', () async {
    final prof = _ProfCompteur();
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        profRepositoryProvider.overrideWithValue(prof),
      ],
    );
    addTearDown(container.dispose);
    final auth = container.read(authControllerProvider);

    await auth.login(
      email: MockData.prof.email,
      password: 'secret',
      role: Role.professeur,
    );
    await container.read(seancesDuJourProvider.future);
    container
        .read(validationsProvider.notifier)
        .valider('s1', 20, AppelMode.manuel);
    expect(prof.chargements, 1);

    await auth.logout();

    // Le cache a été vidé : la prochaine lecture recharge depuis la source.
    await container.read(seancesDuJourProvider.future);
    expect(prof.chargements, 2);
    expect(container.read(validationsProvider), isEmpty);
  });
}
