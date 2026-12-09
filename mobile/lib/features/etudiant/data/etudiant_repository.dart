import '../../../core/mock/mock_data.dart';
import '../../../core/models/models.dart';

/// Contrat de l'espace étudiant.
/// Semaine 2 : GET /api/absences, POST /api/reclamations, GET /api/notifications.
abstract class EtudiantRepository {
  Future<List<ModuleStat>> statsModules();
  List<Absence> absences();
  List<AppNotification> notifications();
  List<JourEtat> semaine();
  int serie();
}

class FakeEtudiantRepository implements EtudiantRepository {
  @override
  Future<List<ModuleStat>> statsModules() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    return MockData.moduleStats;
  }

  @override
  List<Absence> absences() => MockData.absencesEtudiant();

  @override
  List<AppNotification> notifications() => MockData.notificationsEtudiant();

  @override
  List<JourEtat> semaine() => MockData.semaineEtudiant();

  @override
  int serie() => MockData.serieEnCours;
}
