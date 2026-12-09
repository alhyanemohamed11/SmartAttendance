import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../data/prof_repository.dart';

final profRepositoryProvider = Provider<ProfRepository>((ref) => FakeProfRepository());

final seancesDuJourProvider = FutureProvider<List<Seance>>(
  (ref) => ref.watch(profRepositoryProvider).seancesDuJour(),
);

final historiqueProvider = FutureProvider<List<Seance>>(
  (ref) => ref.watch(profRepositoryProvider).historique(),
);

/// Séances validées pendant la session (id → nombre de présents, mode).
class ValidationsController extends Notifier<Map<String, (int, AppelMode)>> {
  @override
  Map<String, (int, AppelMode)> build() => {};

  void valider(String seanceId, int presents, AppelMode mode) {
    state = {...state, seanceId: (presents, mode)};
  }
}

final validationsProvider =
    NotifierProvider<ValidationsController, Map<String, (int, AppelMode)>>(ValidationsController.new);

/// Applique les validations faites dans l'app à une séance « serveur ».
Seance avecValidation(Seance s, Map<String, (int, AppelMode)> v) {
  final val = v[s.id];
  if (val == null) return s;
  return s.copyWith(validee: true, presents: val.$1, mode: val.$2);
}
