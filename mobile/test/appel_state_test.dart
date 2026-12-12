import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/mock/mock_data.dart';
import 'package:smart_attendance/core/models/models.dart';
import 'package:smart_attendance/features/prof/application/appel_controller.dart';
import 'package:smart_attendance/features/prof/application/prof_providers.dart';
import 'package:smart_attendance/features/prof/data/prof_repository.dart';

void main() {
  test(
    'Analyse faciale simulée : 17 présents, 3 à vérifier, 4 non reconnus',
    () {
      final r = MockData.analyseFaciale();
      expect(r.where((m) => m.statut == PresenceStatus.present).length, 17);
      expect(r.where((m) => m.statut == PresenceStatus.aVerifier).length, 3);
      expect(r.where((m) => m.statut == PresenceStatus.nonReconnu).length, 4);
    },
  );

  test('Finaliser un appel transforme les cas restants en absences', () async {
    final container = ProviderContainer(
      overrides: [
        profRepositoryProvider.overrideWithValue(
          FakeProfRepository(latence: Duration.zero),
        ),
      ],
    );
    addTearDown(container.dispose);
    final n = container.read(appelControllerProvider.notifier);
    await n.charger(MockData.seancesDuJour()[1].id);
    n.appliquerAnalyse(MockData.analyseFaciale());
    n.finaliser();
    final st = container.read(appelControllerProvider);
    expect(st.presents, 17);
    expect(st.absents, 7);
    expect(st.aVerifier, 0);
  });
}
