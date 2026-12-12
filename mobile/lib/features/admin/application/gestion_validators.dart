/// Validations de formulaires de gestion (fonctions pures, testables).
///
/// Chacune renvoie un message d'erreur en français, ou `null` si la valeur
/// est valide. Le serveur reste l'autorité : ces contrôles évitent
/// seulement des allers-retours inutiles.
library;

final RegExp _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
final RegExp _anneeRe = RegExp(r'^(\d{4})/(\d{4})$');

String? validerObligatoire(String? v, {String message = 'Champ obligatoire'}) =>
    (v == null || v.trim().isEmpty) ? message : null;

String? validerEmail(String? v) {
  final s = v?.trim() ?? '';
  if (s.isEmpty) return 'Champ obligatoire';
  return _emailRe.hasMatch(s) ? null : 'Email invalide';
}

/// Code de filière, groupe ou module : 2 à 20 caractères, sans espace.
String? validerCode(String? v) {
  final s = v?.trim() ?? '';
  if (s.isEmpty) return 'Champ obligatoire';
  if (s.length < 2 || s.length > 20) return 'Entre 2 et 20 caractères';
  if (s.contains(RegExp(r'\s'))) return 'Sans espace (ex. SIT201)';
  return null;
}

String? validerMatricule(String? v) {
  final s = v?.trim() ?? '';
  if (s.isEmpty) return 'Champ obligatoire';
  if (s.length < 3 || s.length > 30 || s.contains(RegExp(r'\s'))) {
    return 'Matricule invalide (ex. SIT24-001)';
  }
  return null;
}

/// Volume horaire d'un module : entier de 1 à 300.
String? validerHeures(String? v) {
  final s = v?.trim() ?? '';
  if (s.isEmpty) return 'Champ obligatoire';
  final n = int.tryParse(s);
  if (n == null) return 'Nombre entier attendu';
  if (n < 1 || n > 300) return 'Entre 1 et 300 heures';
  return null;
}

/// Année universitaire `AAAA/AAAA+1`, ex. `2026/2027`.
String? validerAnnee(String? v) {
  final s = v?.trim() ?? '';
  if (s.isEmpty) return 'Champ obligatoire';
  final m = _anneeRe.firstMatch(s);
  if (m == null) return 'Format attendu : 2026/2027';
  if (int.parse(m.group(2)!) != int.parse(m.group(1)!) + 1) {
    return 'Années consécutives attendues (2026/2027)';
  }
  return null;
}

/// Mot de passe initial facultatif : vide accepté, sinon 8 caractères minimum.
String? validerMotDePasseInitial(String? v) {
  final s = v ?? '';
  if (s.isEmpty) return null;
  return s.length >= 8 ? null : '8 caractères minimum';
}

/// Créneau d'une séance : fin après début, 6 h maximum.
String? validerCreneau(DateTime debut, DateTime fin) {
  if (!fin.isAfter(debut))
    return 'L\u2019heure de fin doit être après le début.';
  if (fin.difference(debut) > const Duration(hours: 6)) {
    return 'Une séance dure au maximum 6 h.';
  }
  return null;
}

/// Année universitaire en cours : à partir de septembre, `AAAA/AAAA+1`.
String anneeUniversitaireCourante([DateTime? maintenant]) {
  final d = maintenant ?? DateTime.now();
  final debut = d.month >= 9 ? d.year : d.year - 1;
  return '$debut/${debut + 1}';
}
