import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_json.dart';
import 'prof_repository.dart';

/// Espace professeur via FastAPI (`docs/CONTRAT_API.md` §3.4).
///
/// Le serveur vérifie que le professeur n'accède qu'à ses propres séances ;
/// toute erreur `{code, message}` est levée sous forme d'[ApiException].
class ApiProfRepository implements ProfRepository {
  ApiProfRepository(this._api, {DateTime Function()? maintenant})
      : _maintenant = maintenant ?? DateTime.now;

  final ApiClient _api;
  final DateTime Function() _maintenant;

  static const int _limite = 500;

  @override
  Future<List<Seance>> seancesDuJour() => seancesParDate(_maintenant());

  @override
  Future<List<Seance>> seancesParDate(DateTime jour) async => apiList(
        await _api.get(
          '/api/seances',
          query: {'date': apiDate(jour), 'limit': _limite},
        ),
        Seance.fromJson,
      );

  @override
  Future<List<Seance>> historique() async => apiList(
        await _api.get(
          '/api/seances',
          query: {'statut': 'validee', 'limit': _limite},
        ),
        Seance.fromJson,
      );

  @override
  Future<Seance> seanceParId(String id) async =>
      apiParse(await _api.get('/api/seances/$id'), Seance.fromJson);

  @override
  Future<AppelData> appel(String seanceId) async =>
      apiParse(await _api.get('/api/seances/$seanceId/appel'), AppelData.fromJson);

  @override
  Future<AppelData> enregistrerBrouillon(
    String seanceId,
    BrouillonAppel brouillon,
  ) async =>
      apiParse(
        await _api.put('/api/seances/$seanceId/appel', body: brouillon.toJson()),
        AppelData.fromJson,
      );

  @override
  Future<ValiderResultat> validerAppel(ValiderRequest requete) async {
    // Inutile d'aller jusqu'au serveur : il refuserait avec la même erreur.
    if (!requete.estDefinitif) {
      throw const ApiException(
        code: 'statut_non_final',
        message:
            'Tranchez les étudiants « à vérifier » et « non reconnus » avant de valider.',
        statusCode: 422,
      );
    }
    return apiParse(
      await _api.post('/api/absences/valider', body: requete.toJson()),
      ValiderResultat.fromJson,
    );
  }

  // ------------------------------------------- Maquette (non disponible)

  static UnsupportedError _maquette(String ecran) => UnsupportedError(
        'Cet écran de la maquette n\u2019est pas encore connecté à l\u2019API '
        '($ecran). Utiliser USE_MOCK=true ou attendre son branchement.',
      );

  @override
  List<Seance> seancesPour(DateTime jour) => throw _maquette('F6 : séances');

  @override
  Seance? seance(String id) => throw _maquette('F6 : séance');

  @override
  List<Etudiant> etudiantsDuGroupe(String groupe) =>
      throw _maquette('F6 : liste d\u2019appel');

  /// La reconnaissance faciale relève de l'étape IA : tant qu'elle n'est pas
  /// branchée, l'app se comporte comme si le service IA était indisponible
  /// (repli sur l'appel manuel, voir `CONTRAT_API.md` §5.3).
  @override
  Future<List<FaceMatch>> analyserPhotos(int nbPhotos) async {
    throw const ApiException(
      code: 'service_ia_indisponible',
      message: 'La reconnaissance n\u2019est pas encore branchée. Utilisez l\u2019appel manuel.',
      statusCode: 503,
    );
  }
}
