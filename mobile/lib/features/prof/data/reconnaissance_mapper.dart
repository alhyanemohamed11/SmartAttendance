
import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';

List<FaceMatch> convertirReconnaissance(
  Reconnaissance reconnaissance,
  List<Etudiant> etudiants,
) {
  final ids = etudiants.map((e) => e.id).toSet();

  final resultats = <String, ReconnaissanceResultat>{};

  for (final resultat in reconnaissance.resultats) {
    if (!ids.contains(resultat.etudiantId)) {
      throw StateError('Étudiant extérieur au groupe.');
    }

    if (resultats.containsKey(resultat.etudiantId)) {
      throw StateError('Résultat IA dupliqué.');
    }

    if (resultat.statut == PresenceStatus.absent) {
      throw StateError(
        'Le moteur IA ne peut pas déclarer une absence.',
      );
    }

    resultats[resultat.etudiantId] = resultat;
  }

  return [
    for (final etudiant in etudiants)
      () {
        final distance = reconnaissance.estDistance
            ? resultats[etudiant.id]?.score
            : null;
        return FaceMatch(
          etudiant: etudiant,
          statut: resultats[etudiant.id]?.statut ??
              PresenceStatus.nonReconnu,
          distance: distance,
          confiance:
              distance == null ? null : confianceFromDistance(distance),
        );
      }(),
  ];
}
