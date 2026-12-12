import '../../../core/mock/mock_data.dart';
import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import '../../../core/network/api_exception.dart';

/// Contrat de l'espace étudiant (`docs/CONTRAT_API.md` §3.5 à 3.7).
///
/// - Mode réel : `ApiEtudiantRepository` (FastAPI).
/// - Mode `USE_MOCK=true` : [FakeEtudiantRepository] (données en mémoire).
///
/// Le serveur ne renvoie à un étudiant que ses propres absences,
/// réclamations et notifications.
abstract class EtudiantRepository {
  // ------------------------------------------------------------ API (F5)

  /// Données de l'accueil (`GET /api/me/accueil`).
  Future<AccueilEtudiant> accueil();

  /// Mes absences (`GET /api/absences`), éventuellement filtrées.
  Future<List<Absence>> mesAbsences({AbsenceStatut? statut});

  /// Mes réclamations (`GET /api/reclamations`).
  Future<List<Reclamation>> mesReclamations();

  /// Dépose une réclamation sur une absence non justifiée
  /// (`POST /api/reclamations`).
  Future<Reclamation> deposerReclamation(ReclamationCreate requete);

  /// Mes notifications (`GET /api/notifications`).
  Future<List<AppNotification>> mesNotifications({
    bool nonLuesSeulement = false,
  });

  /// Marque une notification lue (`POST /api/notifications/{id}/lire`).
  Future<void> marquerLue(String id);

  /// Marque toutes les notifications lues (`POST /api/notifications/lire-tout`).
  Future<void> toutMarquerLu();

  // ------------------------------------------- Maquette (écrans migrés en F7)
  //
  // Méthodes synchrones encore utilisées par les écrans de la maquette.
  // Elles ne fonctionnent qu'en mode `USE_MOCK=true` et disparaîtront quand
  // F7 aura branché l'espace étudiant sur les méthodes ci-dessus.

  Future<List<ModuleStat>> statsModules();
  List<Absence> absences();
  List<AppNotification> notifications();
  List<JourEtat> semaine();
  int serie();
}

/// Implémentation fictive : données de [MockData], état conservé en mémoire,
/// mêmes règles que le serveur.
class FakeEtudiantRepository implements EtudiantRepository {
  FakeEtudiantRepository({this.latence = const Duration(milliseconds: 350)});

  /// Délai simulé des réponses (mettre [Duration.zero] dans les tests).
  final Duration latence;

  List<Absence> _absences = MockData.absencesEtudiant();
  List<AppNotification> _notifications = MockData.notificationsEtudiant();
  final List<Reclamation> _reclamations = [];

  Future<void> _attendre() => Future<void>.delayed(latence);

  // ------------------------------------------------------------ API (F5)

  @override
  Future<AccueilEtudiant> accueil() async {
    await _attendre();
    final seances = MockData.seancesDuJour();
    return AccueilEtudiant(
      groupe: MockData.g1,
      assiduite: 0.88,
      absences: 6,
      seances: 54,
      serie: MockData.serieEnCours,
      semaine: MockData.semaineEtudiant(),
      prochaineSeance: seances.length > 1
          ? seances[1]
          : (seances.isEmpty ? null : seances.first),
      statsModules: MockData.moduleStats,
      nonLues: _notifications.where((n) => !n.lue).length,
    );
  }

  @override
  Future<List<Absence>> mesAbsences({AbsenceStatut? statut}) async {
    await _attendre();
    return [
      for (final a in _absences)
        if (statut == null || a.statut == statut) a,
    ];
  }

  @override
  Future<List<Reclamation>> mesReclamations() async {
    await _attendre();
    return List<Reclamation>.unmodifiable(_reclamations);
  }

  @override
  Future<Reclamation> deposerReclamation(ReclamationCreate requete) async {
    await _attendre();
    final index = _absences.indexWhere((a) => a.id == requete.absenceId);
    if (index < 0) {
      throw const ApiException(
        code: 'introuvable',
        message: 'Absence introuvable.',
        statusCode: 404,
      );
    }
    final absence = _absences[index];
    if (absence.statut != AbsenceStatut.nonJustifiee) {
      throw const ApiException(
        code: 'absence_non_reclamable',
        message: 'Cette absence ne peut pas faire l\u2019objet d\u2019une réclamation.',
        statusCode: 409,
      );
    }
    final reclamation = Reclamation(
      id: absence.id,
      absenceId: absence.id,
      etudiant: MockData.etudiants.first,
      module: absence.module,
      dateAbsence: absence.debut,
      motif: motifLabel(requete.motifCode),
      motifCode: requete.motifCode,
      description: requete.description.trim(),
      creeLe: DateTime.now(),
      justificatif: requete.justificatifNom,
      mode: absence.mode,
      distance: absence.score,
    );
    _reclamations.add(reclamation);
    _absences = [
      for (final a in _absences)
        if (a.id == absence.id)
          a.copyWith(
            statut: AbsenceStatut.enReclamation,
            reclamationId: reclamation.id,
          )
        else
          a,
    ];
    return reclamation;
  }

  @override
  Future<List<AppNotification>> mesNotifications({
    bool nonLuesSeulement = false,
  }) async {
    await _attendre();
    return [
      for (final n in _notifications)
        if (!nonLuesSeulement || !n.lue) n,
    ];
  }

  @override
  Future<void> marquerLue(String id) async {
    await _attendre();
    _notifications = [
      for (final n in _notifications) n.id == id ? n.copyWith(lue: true) : n,
    ];
  }

  @override
  Future<void> toutMarquerLu() async {
    await _attendre();
    _notifications = [for (final n in _notifications) n.copyWith(lue: true)];
  }

  // ------------------------------------------------------------- Maquette

  @override
  Future<List<ModuleStat>> statsModules() async {
    await Future<void>.delayed(
      latence == Duration.zero
          ? Duration.zero
          : const Duration(milliseconds: 600),
    );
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
