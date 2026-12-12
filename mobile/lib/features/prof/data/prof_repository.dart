import '../../../core/mock/mock_data.dart';
import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import '../../../core/network/api_exception.dart';

/// Contrat d'accès aux données du professeur (`docs/CONTRAT_API.md` §3.4).
///
/// - Mode réel : `ApiProfRepository` (FastAPI).
/// - Mode `USE_MOCK=true` : [FakeProfRepository] (données en mémoire).
///
/// Les erreurs du serveur sont levées sous forme d'[ApiException]
/// (`code` + `message` prêts à afficher).
abstract class ProfRepository {
  // ------------------------------------------------------------ API (F5)

  /// Séances du jour du professeur (`GET /api/seances?date=`).
  Future<List<Seance>> seancesDuJour();

  /// Séances d'un jour donné (`GET /api/seances?date=YYYY-MM-DD`).
  Future<List<Seance>> seancesParDate(DateTime jour);

  /// Séances validées du professeur (`GET /api/seances?statut=validee`).
  Future<List<Seance>> historique();

  /// Détail d'une séance (`GET /api/seances/{id}`).
  Future<Seance> seanceParId(String id);

  /// Liste d'appel : séance, étudiants et brouillon éventuel
  /// (`GET /api/seances/{id}/appel`).
  Future<AppelData> appel(String seanceId);

  /// Enregistre le brouillon de l'appel (`PUT /api/seances/{id}/appel`).
  Future<AppelData> enregistrerBrouillon(
    String seanceId,
    BrouillonAppel brouillon,
  );

  /// Valide l'appel (`POST /api/absences/valider`). Seuls `present` et
  /// `absent` sont acceptés : le professeur tranche tous les autres cas.
  Future<ValiderResultat> validerAppel(ValiderRequest requete);

  // ------------------------------------- Maquette (écrans migrés en F6/F9)
  //
  // Ces méthodes synchrones alimentent encore les écrans de la maquette.
  // Elles ne fonctionnent qu'en mode `USE_MOCK=true` ; le repository API les
  // refuse. Elles disparaîtront quand F6 (séances, appel) et F9 (caméra)
  // auront branché les écrans sur les méthodes ci-dessus.

  List<Seance> seancesPour(DateTime jour);
  Seance? seance(String id);
  List<Etudiant> etudiantsDuGroupe(String groupe);
  Future<List<FaceMatch>> analyserPhotos(int nbPhotos);
}

/// Implémentation fictive : données de [MockData], état conservé en mémoire
/// (brouillons et validations), mêmes règles que le serveur.
class FakeProfRepository implements ProfRepository {
  FakeProfRepository({this.latence = const Duration(milliseconds: 350)});

  /// Délai simulé des réponses (mettre [Duration.zero] dans les tests).
  final Duration latence;

  final Map<String, Seance> _validees = {};
  final Map<String, Map<String, PresenceStatus>> _brouillons = {};
  final Map<String, AppelMode> _modes = {};

  Future<void> _attendre([Duration? d]) => Future<void>.delayed(d ?? latence);

  Seance _appliquer(Seance s) => _validees[s.id] ?? s;

  // ------------------------------------------------------------ API (F5)

  @override
  Future<List<Seance>> seancesDuJour() async {
    await _attendre(
      latence == Duration.zero ? Duration.zero : const Duration(milliseconds: 650),
    );
    return [for (final s in MockData.seancesDuJour()) _appliquer(s)];
  }

  @override
  Future<List<Seance>> seancesParDate(DateTime jour) async {
    await _attendre();
    return [for (final s in MockData.seancesPour(jour)) _appliquer(s)];
  }

  @override
  Future<List<Seance>> historique() async {
    await _attendre(
      latence == Duration.zero ? Duration.zero : const Duration(milliseconds: 500),
    );
    return [
      ...MockData.historique(),
      ..._validees.values,
    ];
  }

  @override
  Future<Seance> seanceParId(String id) async {
    await _attendre();
    final s = MockData.seanceById(id);
    if (s == null) throw _introuvable('Séance introuvable.');
    return _appliquer(s);
  }

  @override
  Future<AppelData> appel(String seanceId) async {
    await _attendre();
    return _construireAppel(seanceId);
  }

  @override
  Future<AppelData> enregistrerBrouillon(
    String seanceId,
    BrouillonAppel brouillon,
  ) async {
    await _attendre();
    final seance = _chargerSeance(seanceId);
    if (seance.validee) throw _dejaValidee();
    final ids = {for (final e in MockData.etudiants) e.id};
    for (final s in brouillon.statuts) {
      if (!ids.contains(s.etudiantId)) throw _horsGroupe();
    }
    _brouillons[seanceId] = {
      for (final s in brouillon.statuts) s.etudiantId: s.statut,
    };
    _modes[seanceId] = brouillon.mode;
    return _construireAppel(seanceId);
  }

  @override
  Future<ValiderResultat> validerAppel(ValiderRequest requete) async {
    await _attendre();
    final seance = _chargerSeance(requete.seanceId);
    if (seance.validee) throw _dejaValidee();
    if (!requete.estDefinitif) {
      throw const ApiException(
        code: 'statut_non_final',
        message:
            'Tranchez les étudiants « à vérifier » et « non reconnus » avant de valider.',
        statusCode: 422,
      );
    }
    final attendus = {for (final e in MockData.etudiants) e.id};
    final recus = {for (final s in requete.statuts) s.etudiantId};
    if (recus.length != requete.statuts.length ||
        recus.difference(attendus).isNotEmpty) {
      throw _horsGroupe();
    }
    if (attendus.difference(recus).isNotEmpty) {
      throw const ApiException(
        code: 'appel_incomplet',
        message: 'L\u2019appel doit contenir tous les étudiants du groupe.',
        statusCode: 422,
      );
    }
    final presents =
        requete.statuts.where((s) => s.statut == PresenceStatus.present).length;
    final absents = requete.statuts.length - presents;
    final validee = seance.copyWith(
      validee: true,
      presents: presents,
      mode: requete.mode,
    );
    _validees[seance.id] = validee;
    _brouillons.remove(seance.id);
    return ValiderResultat(
      seance: validee,
      presents: presents,
      absents: absents,
      absencesCreees: absents,
      notificationsEnvoyees: absents,
    );
  }

  // --------------------------------------------------------------- Interne

  Seance _chargerSeance(String id) {
    final s = MockData.seanceById(id);
    if (s == null) throw _introuvable('Séance introuvable.');
    return _appliquer(s);
  }

  AppelData _construireAppel(String seanceId) {
    final seance = _chargerSeance(seanceId);
    final brouillon = _brouillons[seanceId] ?? const <String, PresenceStatus>{};
    return AppelData(
      seance: seance,
      mode: _modes[seanceId],
      etudiants: [
        for (final e in MockData.etudiants)
          AppelEtudiant(
            etudiant: e,
            statut: brouillon[e.id] ?? PresenceStatus.absent,
          ),
      ],
    );
  }

  ApiException _introuvable(String message) =>
      ApiException(code: 'introuvable', message: message, statusCode: 404);

  ApiException _dejaValidee() => const ApiException(
        code: 'seance_deja_validee',
        message: 'L\u2019appel de cette séance est déjà validé.',
        statusCode: 409,
      );

  ApiException _horsGroupe() => const ApiException(
        code: 'etudiant_hors_groupe',
        message: 'Un étudiant ne fait pas partie du groupe de la séance.',
        statusCode: 422,
      );

  // ------------------------------------------------------------- Maquette

  @override
  List<Seance> seancesPour(DateTime jour) =>
      [for (final s in MockData.seancesPour(jour)) _appliquer(s)];

  @override
  Seance? seance(String id) {
    final s = MockData.seanceById(id);
    return s == null ? null : _appliquer(s);
  }

  @override
  List<Etudiant> etudiantsDuGroupe(String groupe) => MockData.etudiants;

  @override
  Future<List<FaceMatch>> analyserPhotos(int nbPhotos) async =>
      MockData.analyseFaciale();
}
