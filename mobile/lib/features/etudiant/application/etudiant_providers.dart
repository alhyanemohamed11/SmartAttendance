import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../data/etudiant_repository.dart';

final etudiantRepositoryProvider = Provider<EtudiantRepository>((ref) => FakeEtudiantRepository());

final statsModulesProvider = FutureProvider<List<ModuleStat>>(
  (ref) => ref.watch(etudiantRepositoryProvider).statsModules(),
);

class AbsencesController extends Notifier<List<Absence>> {
  @override
  List<Absence> build() => ref.read(etudiantRepositoryProvider).absences();

  void deposerReclamation(String absenceId) {
    state = [
      for (final a in state)
        if (a.id == absenceId) a.copyWith(statut: AbsenceStatut.enReclamation) else a,
    ];
  }
}

final absencesProvider = NotifierProvider<AbsencesController, List<Absence>>(AbsencesController.new);

class NotificationsController extends Notifier<List<AppNotification>> {
  @override
  List<AppNotification> build() => ref.read(etudiantRepositoryProvider).notifications();

  void lire(String id) => state = [for (final n in state) n.id == id ? n.copyWith(lue: true) : n];

  void toutLire() => state = [for (final n in state) n.copyWith(lue: true)];

  void ajouter(AppNotification n) => state = [n, ...state];
}

final notificationsProvider =
    NotifierProvider<NotificationsController, List<AppNotification>>(NotificationsController.new);

final nonLuesProvider = Provider<int>(
  (ref) => ref.watch(notificationsProvider).where((n) => !n.lue).length,
);
