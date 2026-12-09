import '../../../core/mock/mock_data.dart';
import '../../../core/models/models.dart';

class DashboardStats {
  const DashboardStats({
    required this.tauxGlobal,
    required this.tauxSemaine,
    required this.etudiants,
    required this.professeurs,
    required this.seancesSemaine,
    required this.groupes,
    required this.journal,
  });

  final double tauxGlobal;
  final List<double> tauxSemaine;
  final int etudiants;
  final int professeurs;
  final int seancesSemaine;
  final List<GroupeStat> groupes;
  final List<JournalEntry> journal;
}

/// Contrat administrateur. Semaine 2 : routes /api/utilisateurs,
/// /api/enrolement/visage, /api/reclamations…
abstract class AdminRepository {
  Future<DashboardStats> dashboard();
  List<AppUser> utilisateurs();
  Set<String> etudiantsEnroles();
  List<Reclamation> reclamations();
}

class FakeAdminRepository implements AdminRepository {
  @override
  Future<DashboardStats> dashboard() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    return DashboardStats(
      tauxGlobal: 0.88,
      tauxSemaine: MockData.tauxSemaine,
      etudiants: 312,
      professeurs: 24,
      seancesSemaine: 86,
      groupes: MockData.groupes,
      journal: MockData.journal(),
    );
  }

  @override
  List<AppUser> utilisateurs() => MockData.utilisateurs();

  @override
  Set<String> etudiantsEnroles() => MockData.etudiantsEnroles();

  @override
  List<Reclamation> reclamations() => MockData.reclamations();
}
