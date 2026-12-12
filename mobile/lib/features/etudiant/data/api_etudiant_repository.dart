import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_json.dart';
import 'etudiant_repository.dart';

/// Espace étudiant via FastAPI (`docs/CONTRAT_API.md` §3.5 à 3.7).
///
/// Le serveur ne renvoie que les données de l'étudiant connecté ; toute
/// erreur `{code, message}` est levée sous forme d'`ApiException`.
class ApiEtudiantRepository implements EtudiantRepository {
  ApiEtudiantRepository(this._api);

  final ApiClient _api;

  static const int _limite = 500;

  @override
  Future<AccueilEtudiant> accueil() async =>
      apiParse(await _api.get('/api/me/accueil'), AccueilEtudiant.fromJson);

  @override
  Future<List<Absence>> mesAbsences({AbsenceStatut? statut}) async => apiList(
        await _api.get(
          '/api/absences',
          query: {'statut': statut?.api, 'limit': _limite},
        ),
        Absence.fromJson,
      );

  @override
  Future<List<Reclamation>> mesReclamations() async => apiList(
        await _api.get('/api/reclamations', query: {'limit': _limite}),
        Reclamation.fromJson,
      );

  @override
  Future<Reclamation> deposerReclamation(ReclamationCreate requete) async =>
      apiParse(
        await _api.post('/api/reclamations', body: requete.toJson()),
        Reclamation.fromJson,
      );

  @override
  Future<List<AppNotification>> mesNotifications({
    bool nonLuesSeulement = false,
  }) async =>
      apiList(
        await _api.get(
          '/api/notifications',
          query: {
            'non_lues': nonLuesSeulement ? true : null,
            'limit': _limite,
          },
        ),
        AppNotification.fromJson,
      );

  @override
  Future<void> marquerLue(String id) async {
    await _api.post('/api/notifications/$id/lire');
  }

  @override
  Future<void> toutMarquerLu() async {
    await _api.post('/api/notifications/lire-tout');
  }

  // ------------------------------------------- Maquette (non disponible)

  static UnsupportedError _maquette(String ecran) => UnsupportedError(
        'Cet écran de la maquette n\u2019est pas encore connecté à l\u2019API '
        '($ecran). Utiliser USE_MOCK=true ou attendre son branchement.',
      );

  /// Les statistiques par module viennent de l'accueil.
  @override
  Future<List<ModuleStat>> statsModules() async => (await accueil()).statsModules;

  @override
  List<Absence> absences() => throw _maquette('F7 : absences');

  @override
  List<AppNotification> notifications() => throw _maquette('F7 : notifications');

  @override
  List<JourEtat> semaine() => throw _maquette('F7 : accueil');

  @override
  int serie() => throw _maquette('F7 : accueil');
}
