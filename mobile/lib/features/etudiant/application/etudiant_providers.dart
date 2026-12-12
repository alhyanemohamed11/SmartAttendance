import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';
import '../../../core/providers.dart';
import '../data/api_etudiant_repository.dart';
import '../data/etudiant_repository.dart';

/// `USE_MOCK=true` : données fictives en mémoire. Sinon : API FastAPI.
final etudiantRepositoryProvider = Provider<EtudiantRepository>((ref) {
  if (AppConfig.useMock) return FakeEtudiantRepository();
  return ApiEtudiantRepository(ref.watch(apiClientProvider));
});

/// Accueil de l'étudiant : assiduité, série, semaine, stats par module.
final accueilEtudiantProvider = FutureProvider.autoDispose<AccueilEtudiant>(
  (ref) => ref.watch(etudiantRepositoryProvider).accueil(),
);

/// Absences de l'étudiant connecté.
final mesAbsencesProvider = FutureProvider.autoDispose<List<Absence>>(
  (ref) => ref.watch(etudiantRepositoryProvider).mesAbsences(),
);

/// Réclamations de l'étudiant connecté.
final mesReclamationsProvider = FutureProvider.autoDispose<List<Reclamation>>(
  (ref) => ref.watch(etudiantRepositoryProvider).mesReclamations(),
);

/// Notifications de l'étudiant connecté.
final mesNotificationsProvider =
    FutureProvider.autoDispose<List<AppNotification>>(
      (ref) => ref.watch(etudiantRepositoryProvider).mesNotifications(),
    );

final statsModulesProvider = FutureProvider<List<ModuleStat>>(
  (ref) => ref.watch(etudiantRepositoryProvider).statsModules(),
);

class AbsencesController extends Notifier<List<Absence>> {
  @override
  List<Absence> build() => ref.read(etudiantRepositoryProvider).absences();

  void deposerReclamation(String absenceId) {
    state = [
      for (final a in state)
        if (a.id == absenceId)
          a.copyWith(statut: AbsenceStatut.enReclamation)
        else
          a,
    ];
  }
}

final absencesProvider = NotifierProvider<AbsencesController, List<Absence>>(
  AbsencesController.new,
);

class NotificationsController extends Notifier<List<AppNotification>> {
  @override
  List<AppNotification> build() =>
      ref.read(etudiantRepositoryProvider).notifications();

  void lire(String id) =>
      state = [for (final n in state) n.id == id ? n.copyWith(lue: true) : n];

  void toutLire() => state = [for (final n in state) n.copyWith(lue: true)];

  void ajouter(AppNotification n) => state = [n, ...state];
}

final notificationsProvider =
    NotifierProvider<NotificationsController, List<AppNotification>>(
      NotificationsController.new,
    );

final nonLuesProvider = Provider<int>(
  (ref) =>
      ref
          .watch(mesNotificationsProvider)
          .asData
          ?.value
          .where((n) => !n.lue)
          .length ??
      0,
);
