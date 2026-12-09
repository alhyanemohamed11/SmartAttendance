import '../../../core/mock/mock_data.dart';
import '../../../core/models/models.dart';

/// Contrat d'accès aux données du professeur.
/// Semaine 2 : GET /api/seances, POST /api/absences/valider.
/// Semaine 3-4 : POST /api/reconnaissance (multipart, photos de la salle).
abstract class ProfRepository {
  Future<List<Seance>> seancesDuJour();
  List<Seance> seancesPour(DateTime jour);
  Future<List<Seance>> historique();
  Seance? seance(String id);
  List<Etudiant> etudiantsDuGroupe(String groupe);
  Future<List<FaceMatch>> analyserPhotos(int nbPhotos);
}

class FakeProfRepository implements ProfRepository {
  @override
  Future<List<Seance>> seancesDuJour() async {
    await Future<void>.delayed(const Duration(milliseconds: 650));
    return MockData.seancesDuJour();
  }

  @override
  List<Seance> seancesPour(DateTime jour) => MockData.seancesPour(jour);

  @override
  Future<List<Seance>> historique() async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return MockData.historique();
  }

  @override
  Seance? seance(String id) => MockData.seanceById(id);

  @override
  List<Etudiant> etudiantsDuGroupe(String groupe) => MockData.etudiants;

  @override
  Future<List<FaceMatch>> analyserPhotos(int nbPhotos) async => MockData.analyseFaciale();
}
