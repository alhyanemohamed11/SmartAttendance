import '../../../core/models/api_models.dart';
import '../../../core/models/json_utils.dart';
import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import 'gestion_repository.dart';

/// Gestion réelle via FastAPI (`docs/CONTRAT_API.md` §3.2 à 3.4).
///
/// Les autorisations (rôle administrateur) sont vérifiées par le serveur ;
/// toute erreur `{code, message}` devient une [GestionException].
class ApiGestionRepository implements GestionRepository {
  ApiGestionRepository(this._api);

  final ApiClient _api;

  static const int _limite = 500;

  Future<T> _garde<T>(Future<T> Function() appel) async {
    try {
      return await appel();
    } on ApiException catch (e) {
      throw GestionException(e.message, code: e.code);
    }
  }

  Map<String, dynamic> _objet(dynamic json) {
    if (json is! Map) {
      throw const GestionException(
        'Réponse du serveur invalide.',
        code: 'reponse_invalide',
      );
    }
    return Map<String, dynamic>.from(json);
  }

  @override
  Future<List<Filiere>> filieres() => _garde(
    () async => jsonList(
      await _api.get('/api/filieres', query: {'limit': _limite}),
      Filiere.fromJson,
    ),
  );

  @override
  Future<List<Groupe>> groupes({String? filiereId}) => _garde(
    () async => jsonList(
      await _api.get(
        '/api/groupes',
        query: {'filiere_id': filiereId, 'limit': _limite},
      ),
      Groupe.fromJson,
    ),
  );

  @override
  Future<List<ModuleInfo>> modules({String? filiereId}) => _garde(
    () async => jsonList(
      await _api.get(
        '/api/modules',
        query: {'filiere_id': filiereId, 'limit': _limite},
      ),
      ModuleInfo.fromJson,
    ),
  );

  @override
  Future<List<Affectation>> affectations() => _garde(
    () async => jsonList(
      await _api.get('/api/affectations', query: {'limit': _limite}),
      Affectation.fromJson,
    ),
  );

  @override
  Future<List<AppUser>> professeurs() => _garde(
    () async => jsonList(
      await _api.get(
        '/api/utilisateurs',
        query: {'role': 'professeur', 'actif': true, 'limit': _limite},
      ),
      AppUser.fromJson,
    ),
  );

  @override
  Future<List<Seance>> seances() => _garde(
    () async => jsonList(
      await _api.get('/api/seances', query: {'limit': _limite}),
      Seance.fromJson,
    ),
  );

  @override
  Future<Filiere> creerFiliere(FiliereCreate requete) => _garde(
    () async => Filiere.fromJson(
      _objet(await _api.post('/api/filieres', body: requete.toJson())),
    ),
  );

  @override
  Future<Groupe> creerGroupe(GroupeCreate requete) => _garde(
    () async => Groupe.fromJson(
      _objet(await _api.post('/api/groupes', body: requete.toJson())),
    ),
  );

  @override
  Future<ModuleInfo> creerModule(ModuleCreate requete) => _garde(
    () async => ModuleInfo.fromJson(
      _objet(await _api.post('/api/modules', body: requete.toJson())),
    ),
  );

  @override
  Future<Affectation> creerAffectation(AffectationCreate requete) => _garde(
    () async => Affectation.fromJson(
      _objet(await _api.post('/api/affectations', body: requete.toJson())),
    ),
  );

  @override
  Future<Seance> creerSeance(SeanceCreate requete) => _garde(
    () async => Seance.fromJson(
      _objet(await _api.post('/api/seances', body: requete.toJson())),
    ),
  );

  @override
  Future<void> supprimerSeance(String id, {bool confirmerValidee = false}) =>
      _garde(() async {
        final option = confirmerValidee ? '?confirmer_validee=true' : '';
        await _api.delete('/api/seances/${Uri.encodeComponent(id)}$option');
      });

  @override
  Future<UtilisateurCree> creerUtilisateur(UtilisateurCreate requete) => _garde(
    () async => UtilisateurCree.fromJson(
      _objet(await _api.post('/api/utilisateurs', body: requete.toJson())),
    ),
  );
  @override
  Future<void> supprimerGroupe(String id) => _garde(() async {
    await _api.delete('/api/groupes/${Uri.encodeComponent(id)}');
  });
  @override
  Future<void> supprimerModule(String id) => _garde(() async {
    await _api.delete('/api/modules/${Uri.encodeComponent(id)}');
  });
  @override
  Future<void> supprimerAffectation(String id) => _garde(() async {
    await _api.delete('/api/affectations/${Uri.encodeComponent(id)}');
  });
}
