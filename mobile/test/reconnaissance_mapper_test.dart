import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/mock/mock_data.dart';
import 'package:smart_attendance/core/models/api_models.dart';
import 'package:smart_attendance/core/models/models.dart';
import 'package:smart_attendance/features/prof/application/appel_controller.dart';
import 'package:smart_attendance/features/prof/application/prof_providers.dart';
import 'package:smart_attendance/features/prof/data/prof_repository.dart';
import 'package:smart_attendance/features/prof/data/reconnaissance_mapper.dart';

/// Appel facial réel : `ReconnaissanceOut` (CONTRAT_API.md §5.2) → écran des
/// résultats. L'IA propose ; seul le professeur décide des absences.

Etudiant _e(String id) => Etudiant(
  id: id,
  prenom: 'P$id',
  nom: 'N$id',
  matricule: 'M$id',
  groupe: 'SIT2 – G1',
  avatarIndex: 0,
);

Reconnaissance _reco(List<Map<String, Object?>> resultats, {String id = 's1'}) =>
    Reconnaissance.fromJson({
      'seance_id': id,
      'mode': 'visage',
      'metrique': 'distance_euclidienne',
      'seuils': {'bas': 0.9, 'haut': 1.1},
      'nb_photos': 11,
      'nb_visages_detectes': 15,
      'resultats': resultats,
    });

void main() {
  final groupe = [_e('e1'), _e('e2'), _e('e3')];

  group('convertirReconnaissance', () {
    test('un FaceMatch par étudiant, dans l’ordre du groupe', () {
      final r = convertirReconnaissance(
        _reco([
          {'etudiant_id': 'e2', 'statut': 'a_verifier', 'score': 1.0},
          {'etudiant_id': 'e1', 'statut': 'present', 'score': 0.512},
        ]),
        groupe,
      );
      expect(r.map((m) => m.etudiant.id), ['e1', 'e2', 'e3']);
      expect(r.map((m) => m.statut), [
        PresenceStatus.present,
        PresenceStatus.aVerifier,
        PresenceStatus.nonReconnu, // absent de la réponse : jamais absent
      ]);
      expect(r[0].distance, closeTo(0.512, 1e-9));
      expect(r[0].confiance, confianceFromDistance(0.512));
      expect(r[2].distance, isNull);
      expect(r[2].confiance, isNull);
    });

    test('refuse un étudiant extérieur au groupe', () {
      expect(
        () => convertirReconnaissance(
          _reco([{'etudiant_id': 'x9', 'statut': 'present', 'score': 0.4}]),
          groupe,
        ),
        throwsStateError,
      );
    });

    test('refuse un doublon', () {
      expect(
        () => convertirReconnaissance(
          _reco([
            {'etudiant_id': 'e1', 'statut': 'present', 'score': 0.4},
            {'etudiant_id': 'e1', 'statut': 'a_verifier', 'score': 1.0},
          ]),
          groupe,
        ),
        throwsStateError,
      );
    });

    test('refuse une absence proposée par l’IA', () {
      expect(
        () => convertirReconnaissance(
          _reco([{'etudiant_id': 'e1', 'statut': 'absent'}]),
          groupe,
        ),
        throwsStateError,
      );
    });
  });

  test('les propositions alimentent l’appel sans créer d’absence', () async {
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
    final ids = n.etudiants.map((e) => e.id).toList();
    expect(ids.length, greaterThan(2));

    n.appliquerAnalyse(
      convertirReconnaissance(
        _reco([
          {'etudiant_id': ids[0], 'statut': 'present', 'score': 0.5},
          {'etudiant_id': ids[1], 'statut': 'a_verifier', 'score': 1.0},
        ]),
        n.etudiants,
      ),
    );
    n.choisirMode(AppelMode.visage);

    final st = container.read(appelControllerProvider);
    expect(st.mode, AppelMode.visage);
    expect(st.total, ids.length);
    expect(st.presents, 1);
    expect(st.aVerifier, 1);
    expect(st.absents, 0);
    expect(st.nonReconnus, ids.length - 2);
    expect(st.estDefinitif, isFalse); // validation impossible avant vérification
  });
}
