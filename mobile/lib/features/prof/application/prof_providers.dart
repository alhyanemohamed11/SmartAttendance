import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';
import '../../../core/providers.dart';
import '../data/api_prof_repository.dart';
import '../data/prof_repository.dart';

/// `USE_MOCK=true` : données fictives en mémoire. Sinon : API FastAPI.
final profRepositoryProvider = Provider<ProfRepository>((ref) {
  if (AppConfig.useMock) return FakeProfRepository();
  return ApiProfRepository(ref.watch(apiClientProvider));
});

final seancesDuJourProvider = FutureProvider<List<Seance>>(
  (ref) => ref.watch(profRepositoryProvider).seancesDuJour(),
);

final historiqueProvider = FutureProvider<List<Seance>>(
  (ref) => ref.watch(profRepositoryProvider).historique(),
);

/// Séances d'un jour (clé : jour sans l'heure, ex. `DateUtils.dateOnly`).
final seancesParDateProvider = FutureProvider.autoDispose
    .family<List<Seance>, DateTime>(
      (ref, jour) => ref.watch(profRepositoryProvider).seancesParDate(jour),
    );

/// Détail d'une séance (clé : id de la séance).
final seanceProvider = FutureProvider.autoDispose.family<Seance, String>(
  (ref, id) => ref.watch(profRepositoryProvider).seanceParId(id),
);

/// Liste d'appel d'une séance : étudiants et brouillon éventuel.
final appelProvider = FutureProvider.autoDispose.family<AppelData, String>(
  (ref, seanceId) => ref.watch(profRepositoryProvider).appel(seanceId),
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
    NotifierProvider<ValidationsController, Map<String, (int, AppelMode)>>(
      ValidationsController.new,
    );

/// Applique les validations faites dans l'app à une séance « serveur ».
Seance avecValidation(Seance s, Map<String, (int, AppelMode)> v) {
  final val = v[s.id];
  if (val == null) return s;
  return s.copyWith(validee: true, presents: val.$1, mode: val.$2);
}
