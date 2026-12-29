import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/mock/mock_data.dart';
import 'package:smart_attendance/core/models/models.dart';
import 'package:smart_attendance/core/models/api_models.dart';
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

  test('Appel vocal cumule plus de dix réponses sans rendre absent', () async {
    final container = ProviderContainer(
      overrides: [
        profRepositoryProvider.overrideWithValue(
          FakeProfRepository(latence: Duration.zero),
        ),
      ],
    );
    addTearDown(container.dispose);
    final n = container.read(appelControllerProvider.notifier);
    final seance = MockData.seancesDuJour()[1];
    await n.charger(seance.id);
    n.preparerAppelVoix();
    final ids = n.etudiants.map((e) => e.id).toList();
    expect(ids.length, greaterThan(10));
    expect(container.read(appelControllerProvider).absents, 0);

    for (var tour = 0; tour < 12; tour++) {
      n.fusionnerResultatsVoix(
        Reconnaissance(
          seanceId: seance.id,
          mode: AppelMode.voix,
          metrique: 'similarite_cosinus',
          seuils: const {'present': 0.75, 'verifier': 0.55},
          resultats: [
            for (var i = 0; i < ids.length; i++)
              ReconnaissanceResultat(
                etudiantId: ids[i],
                statut: i == tour
                    ? PresenceStatus.present
                    : PresenceStatus.nonReconnu,
              ),
          ],
        ),
      );
    }
    final state = container.read(appelControllerProvider);
    expect(state.mode, AppelMode.voix);
    expect(state.presents, 12);
    expect(state.absents, 0);
    expect(state.statuts[ids.first], PresenceStatus.present);
    expect(state.estDefinitif, isFalse);

    n.marquer(ids.last, PresenceStatus.absent);
    expect(
      container.read(appelControllerProvider).statuts[ids.last],
      PresenceStatus.absent,
    );
  });
}
