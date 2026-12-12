import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_json.dart';
import 'admin_repository.dart';

/// Espace administrateur via FastAPI (`docs/CONTRAT_API.md` §3.2, 3.6, 3.7).
///
/// Les droits (rôle administrateur) sont vérifiés par le serveur ; toute
/// erreur `{code, message}` est levée sous forme d'`ApiException`.
class ApiAdminRepository implements AdminRepository {
  ApiAdminRepository(this._api);

  final ApiClient _api;

  static const int _limite = 500;

  @override
  Future<DashboardStats> dashboard() async =>
      apiParse(await _api.get('/api/admin/dashboard'), DashboardStats.fromJson);

  @override
  Future<List<AppUser>> comptes({
    Role? role,
    String? recherche,
    String? groupeId,
    bool? actif,
  }) async =>
      apiList(
        await _api.get(
          '/api/utilisateurs',
          query: {
            'role': role?.api,
            'q': recherche?.trim(),
            'groupe_id': groupeId,
            'actif': actif,
            'limit': _limite,
          },
        ),
        AppUser.fromJson,
      );

  @override
  Future<List<Etudiant>> etudiants({
    String? groupeId,
    String? recherche,
    bool? enrole,
  }) async =>
      apiList(
        await _api.get(
          '/api/etudiants',
          query: {
            'groupe_id': groupeId,
            'q': recherche?.trim(),
            'enrole': enrole,
            'limit': _limite,
          },
        ),
        Etudiant.fromJson,
      );

  @override
  Future<List<Reclamation>> listeReclamations({
    ReclamationStatut? statut,
  }) async =>
      apiList(
        await _api.get(
          '/api/reclamations',
          query: {'statut': statut?.api, 'limit': _limite},
        ),
        Reclamation.fromJson,
      );

  @override
  Future<Reclamation> traiterReclamation(
    String id,
    TraiterRequest requete,
  ) async {
    final reponse = await _api.post(
      '/api/reclamations/$id/traiter',
      body: requete.toJson(),
    );
    // Le contrat ne détaille pas le corps de la réponse : si ce n'est pas la
    // réclamation complète, on la relit pour afficher son nouvel état.
    if (reponse is Map && reponse['etudiant'] is Map) {
      return apiParse(reponse, Reclamation.fromJson);
    }
    return apiParse(await _api.get('/api/reclamations/$id'), Reclamation.fromJson);
  }

  @override
  Future<List<JournalEntry>> journal({JournalType? type}) async => apiList(
        await _api.get(
          '/api/admin/journaux',
          query: {'type': type?.api, 'limit': _limite},
        ),
        JournalEntry.fromJson,
      );

  @override
  Future<Parametres> parametres() async =>
      apiParse(await _api.get('/api/parametres'), Parametres.fromJson);

  @override
  Future<Parametres> enregistrerParametres(Parametres parametres) async =>
      apiParse(
        await _api.put('/api/parametres', body: parametres.toJson()),
        Parametres.fromJson,
      );

  // ------------------------------------------- Maquette (non disponible)

  static UnsupportedError _maquette(String ecran) => UnsupportedError(
        'Cet écran de la maquette n\u2019est pas encore connecté à l\u2019API '
        '($ecran). Utiliser USE_MOCK=true ou attendre son branchement.',
      );

  @override
  List<AppUser> utilisateurs() => throw _maquette('F8 : comptes');

  @override
  Set<String> etudiantsEnroles() => throw _maquette('F8 : enrôlement');

  @override
  List<Reclamation> reclamations() => throw _maquette('F8 : réclamations');
}
