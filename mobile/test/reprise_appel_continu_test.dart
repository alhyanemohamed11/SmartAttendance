import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/mock/mock_data.dart';
import 'package:smart_attendance/core/models/models.dart';
import 'package:smart_attendance/features/prof/application/appel_controller.dart';
import 'package:smart_attendance/features/prof/application/prof_providers.dart';
import 'package:smart_attendance/features/prof/data/prof_repository.dart';

void main() {
  test('Reprendre conserve les décisions et bloque les cas à vérifier', () async {
    final c = ProviderContainer(overrides: [
      profRepositoryProvider.overrideWithValue(FakeProfRepository(latence: Duration.zero)),
    ]);
    addTearDown(c.dispose);
    final n = c.read(appelControllerProvider.notifier);
    await n.charger(MockData.seancesDuJour()[1].id);
    n.preparerAppelVoix();
    final id = n.etudiants.first.id;
    n.marquer(id, PresenceStatus.present);
    n.marquer(n.etudiants.last.id, PresenceStatus.aVerifier);
    n.preparerAppelVoix();
    final st = c.read(appelControllerProvider);
    expect(st.statuts[id], PresenceStatus.present);
    expect(st.aVerifier, 1);
    expect(st.estDefinitif, isFalse);
  });
}
