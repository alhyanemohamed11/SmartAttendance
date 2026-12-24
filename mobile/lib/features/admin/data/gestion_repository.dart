import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import '../../../core/models/api_models.dart';

/// Échec d'une opération de gestion (message prêt à afficher).
///
/// [code] reprend les codes du contrat API : `code_existant`,
/// `affectation_existante`, `conflit_horaire`, `matricule_existant`…
class GestionException implements Exception {
  const GestionException(this.message, {this.code = 'erreur_gestion'});

  final String message;
  final String code;

  @override
  String toString() => 'GestionException($code): $message';
}

/// Gestion du référentiel, des séances et des comptes (administrateur).
///
/// - Mode réel : `ApiGestionRepository` (routes de `CONTRAT_API.md` §3.2-3.4).
/// - Mode `USE_MOCK=true` : `FakeGestionRepository` (données en mémoire).
abstract class GestionRepository {
  Future<List<Filiere>> filieres();
  Future<List<Groupe>> groupes({String? filiereId});
  Future<List<ModuleInfo>> modules({String? filiereId});
  Future<List<Affectation>> affectations();

  /// Professeurs actifs (pour les affectations et les séances).
  Future<List<AppUser>> professeurs();

  /// Séances (toutes, pour l'administrateur).
  Future<List<Seance>> seances();

  Future<Filiere> creerFiliere(FiliereCreate requete);
  Future<Groupe> creerGroupe(GroupeCreate requete);
  Future<ModuleInfo> creerModule(ModuleCreate requete);
  Future<Affectation> creerAffectation(AffectationCreate requete);
  Future<Seance> creerSeance(SeanceCreate requete);

  Future<void> supprimerGroupe(String id);
  Future<void> supprimerModule(String id);
  Future<void> supprimerAffectation(String id);

  /// Le serveur refuse un appel validé sans confirmation explicite.
  Future<void> supprimerSeance(String id, {bool confirmerValidee = false});

  /// Crée un compte (Firebase + profil). Le mot de passe généré, s'il y en a
  /// un, n'est renvoyé qu'une seule fois.
  Future<UtilisateurCree> creerUtilisateur(UtilisateurCreate requete);
}
