/// Règles de progression indépendantes du réseau pour l'appel vocal.
class ProgressionAppelVocal {
  const ProgressionAppelVocal();

  int passer({
    required int courant,
    required List<String> ids,
    required Set<String> dejaTranches,
  }) {
    var suivant = courant + 1;
    while (suivant < ids.length && dejaTranches.contains(ids[suivant])) {
      suivant++;
    }
    return suivant;
  }

  /// Une réponse ne peut déplacer l'attendu capturé que si elle identifie
  /// exactement cet attendu et que le professeur ne l'a pas changé depuis.
  int? reponse({
    required int courant,
    required String attenduCapture,
    required String etudiantReconnu,
    required List<String> ids,
  }) {
    if (courant >= ids.length ||
        ids[courant] != attenduCapture ||
        etudiantReconnu != attenduCapture) {
      return null;
    }
    return courant + 1;
  }
}
