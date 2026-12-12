import '../../../core/mock/mock_data.dart';
import '../../../core/models/api_models.dart';
import '../../../core/models/json_utils.dart';
import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import '../../../core/network/api_exception.dart';

/// Enrôlement biométrique d'un groupe (`DashboardOut.enrolement`).
class EnrolementGroupe {
  const EnrolementGroupe({
    required this.groupeId,
    required this.groupe,
    required this.enroles,
    required this.total,
  });

  factory EnrolementGroupe.fromJson(Map<String, dynamic> j) => EnrolementGroupe(
        groupeId: jsonStr(j['groupe_id']),
        groupe: jsonStr(j['groupe']),
        enroles: jsonInt(j['enroles']),
        total: jsonInt(j['total']),
      );

  final String groupeId;
  final String groupe;
  final int enroles;
  final int total;
}

class DashboardStats {
  const DashboardStats({
    required this.tauxGlobal,
    required this.tauxSemaine,
    required this.etudiants,
    required this.professeurs,
    required this.seancesSemaine,
    required this.groupes,
    required this.journal,
    this.reclamationsEnAttente = 0,
    this.enrolement = const <EnrolementGroupe>[],
  });

  /// `DashboardOut` : `GET /api/admin/dashboard`.
  factory DashboardStats.fromJson(Map<String, dynamic> j) => DashboardStats(
        tauxGlobal: jsonDouble(j['taux_global']),
        tauxSemaine: [
          for (final e in (j['taux_semaine'] as List? ?? const <Object?>[]))
            jsonDouble(e),
        ],
        etudiants: jsonInt(j['etudiants']),
        professeurs: jsonInt(j['professeurs']),
        seancesSemaine: jsonInt(j['seances_semaine']),
        reclamationsEnAttente: jsonInt(j['reclamations_en_attente']),
        groupes: jsonList(j['groupes'], GroupeStat.fromJson),
        enrolement: jsonList(j['enrolement'], EnrolementGroupe.fromJson),
        journal: jsonList(j['journal'], JournalEntry.fromJson),
      );

  final double tauxGlobal;
  final List<double> tauxSemaine;
  final int etudiants;
  final int professeurs;
  final int seancesSemaine;
  final List<GroupeStat> groupes;
  final List<JournalEntry> journal;
  final int reclamationsEnAttente;
  final List<EnrolementGroupe> enrolement;

  /// Étudiants enrôlés (visage) tous groupes confondus.
  int get totalEnroles => enrolement.fold(0, (somme, g) => somme + g.enroles);
}

/// Contrat administrateur (`docs/CONTRAT_API.md` §3.2, 3.6, 3.7).
///
/// - Mode réel : `ApiAdminRepository` (FastAPI).
/// - Mode `USE_MOCK=true` : [FakeAdminRepository] (données en mémoire).
///
/// La gestion du référentiel, des séances et la création de comptes sont
/// dans `GestionRepository`.
abstract class AdminRepository {
  // ------------------------------------------------------------ API (F5)

  /// Statistiques globales (`GET /api/admin/dashboard`).
  Future<DashboardStats> dashboard();

  /// Comptes (`GET /api/utilisateurs`).
  Future<List<AppUser>> comptes({
    Role? role,
    String? recherche,
    String? groupeId,
    bool? actif,
  });

  /// Étudiants avec leur statut d'enrôlement (`GET /api/etudiants`).
  Future<List<Etudiant>> etudiants({
    String? groupeId,
    String? recherche,
    bool? enrole,
  });

  /// Réclamations (`GET /api/reclamations`).
  Future<List<Reclamation>> listeReclamations({ReclamationStatut? statut});

  /// Accepte ou refuse une réclamation
  /// (`POST /api/reclamations/{id}/traiter`).
  Future<Reclamation> traiterReclamation(String id, TraiterRequest requete);

  /// Journal d'activité (`GET /api/admin/journaux`).
  Future<List<JournalEntry>> journal({JournalType? type});

  /// Seuils et réglages (`GET /api/parametres`).
  Future<Parametres> parametres();

  /// Modifie les réglages (`PUT /api/parametres`).
  Future<Parametres> enregistrerParametres(Parametres parametres);

  // ------------------------------------------- Maquette (écrans migrés en F8)
  //
  // Méthodes synchrones encore utilisées par les écrans de la maquette.
  // Elles ne fonctionnent qu'en mode `USE_MOCK=true` et disparaîtront quand
  // F8 aura branché l'espace administrateur sur les méthodes ci-dessus.

  List<AppUser> utilisateurs();
  Set<String> etudiantsEnroles();
  List<Reclamation> reclamations();
}

/// Implémentation fictive : données de [MockData], état conservé en mémoire.
class FakeAdminRepository implements AdminRepository {
  FakeAdminRepository({this.latence = const Duration(milliseconds: 350)});

  /// Délai simulé des réponses (mettre [Duration.zero] dans les tests).
  final Duration latence;

  List<Reclamation> _reclamations = MockData.reclamations();
  Parametres _parametres = const Parametres();

  Future<void> _attendre() => Future<void>.delayed(latence);

  // ------------------------------------------------------------ API (F5)

  @override
  Future<DashboardStats> dashboard() async {
    await Future<void>.delayed(
      latence == Duration.zero ? Duration.zero : const Duration(milliseconds: 700),
    );
    final enroles = MockData.etudiantsEnroles();
    final total = MockData.etudiants.length;
    return DashboardStats(
      tauxGlobal: 0.88,
      tauxSemaine: MockData.tauxSemaine,
      etudiants: 312,
      professeurs: 24,
      seancesSemaine: 86,
      groupes: MockData.groupes,
      journal: MockData.journal(),
      reclamationsEnAttente: _reclamations
          .where((r) => r.statut == ReclamationStatut.enAttente)
          .length,
      enrolement: [
        EnrolementGroupe(
          groupeId: 'sit2-g1',
          groupe: MockData.g1,
          enroles: enroles.length,
          total: total,
        ),
      ],
    );
  }

  @override
  Future<List<AppUser>> comptes({
    Role? role,
    String? recherche,
    String? groupeId,
    bool? actif,
  }) async {
    await _attendre();
    final q = recherche?.trim().toLowerCase() ?? '';
    return [
      for (final u in MockData.utilisateurs())
        if ((role == null || u.role == role) &&
            (actif == null || u.actif == actif) &&
            (q.isEmpty ||
                u.nomComplet.toLowerCase().contains(q) ||
                u.email.toLowerCase().contains(q)))
          u,
    ];
  }

  @override
  Future<List<Etudiant>> etudiants({
    String? groupeId,
    String? recherche,
    bool? enrole,
  }) async {
    await _attendre();
    final enroles = MockData.etudiantsEnroles();
    final q = recherche?.trim().toLowerCase() ?? '';
    return [
      for (final e in MockData.etudiants)
        if ((groupeId == null || e.groupeId.isEmpty || e.groupeId == groupeId) &&
            (enrole == null || enroles.contains(e.id) == enrole) &&
            (q.isEmpty ||
                e.nomComplet.toLowerCase().contains(q) ||
                e.matricule.toLowerCase().contains(q)))
          e,
    ];
  }

  @override
  Future<List<Reclamation>> listeReclamations({ReclamationStatut? statut}) async {
    await _attendre();
    return [
      for (final r in _reclamations)
        if (statut == null || r.statut == statut) r,
    ];
  }

  @override
  Future<Reclamation> traiterReclamation(
    String id,
    TraiterRequest requete,
  ) async {
    await _attendre();
    final index = _reclamations.indexWhere((r) => r.id == id);
    if (index < 0) {
      throw const ApiException(
        code: 'introuvable',
        message: 'Réclamation introuvable.',
        statusCode: 404,
      );
    }
    if (_reclamations[index].statut != ReclamationStatut.enAttente) {
      throw const ApiException(
        code: 'reclamation_deja_traitee',
        message: 'Cette réclamation a déjà été traitée.',
        statusCode: 409,
      );
    }
    final traitee = _reclamations[index].copyWith(
      statut: requete.decision,
      reponse: requete.reponse?.trim(),
    );
    _reclamations = [
      for (var i = 0; i < _reclamations.length; i++)
        if (i == index) traitee else _reclamations[i],
    ];
    return traitee;
  }

  @override
  Future<List<JournalEntry>> journal({JournalType? type}) async {
    await _attendre();
    return [
      for (final e in MockData.journal())
        if (type == null || e.type == type) e,
    ];
  }

  @override
  Future<Parametres> parametres() async {
    await _attendre();
    return _parametres;
  }

  @override
  Future<Parametres> enregistrerParametres(Parametres parametres) async {
    await _attendre();
    final erreur = parametres.erreur;
    if (erreur != null) {
      throw ApiException(
        code: 'validation_echouee',
        message: erreur,
        statusCode: 422,
      );
    }
    _parametres = parametres;
    return _parametres;
  }

  // ------------------------------------------------------------- Maquette

  @override
  List<AppUser> utilisateurs() => MockData.utilisateurs();

  @override
  Set<String> etudiantsEnroles() => MockData.etudiantsEnroles();

  @override
  List<Reclamation> reclamations() => MockData.reclamations();
}
