/// Petits formateurs de dates en français (sans dépendance `intl`).
library;

const List<String> _jours = [
  'Lundi',
  'Mardi',
  'Mercredi',
  'Jeudi',
  'Vendredi',
  'Samedi',
  'Dimanche',
];
const List<String> _joursCourts = [
  'Lun',
  'Mar',
  'Mer',
  'Jeu',
  'Ven',
  'Sam',
  'Dim',
];
const List<String> _mois = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];
const List<String> _moisCourts = [
  'janv.',
  'févr.',
  'mars',
  'avr.',
  'mai',
  'juin',
  'juil.',
  'août',
  'sept.',
  'oct.',
  'nov.',
  'déc.',
];

String deux(int n) => n.toString().padLeft(2, '0');

/// 10:30
String heure(DateTime d) => '${deux(d.hour)}:${deux(d.minute)}';

/// Mardi 8 décembre
String jourLong(DateTime d) =>
    '${_jours[d.weekday - 1]} ${d.day} ${_mois[d.month - 1]}';

/// 8 déc.
String dateCourte(DateTime d) => '${d.day} ${_moisCourts[d.month - 1]}';

/// Lun, Mar…
String jourCourt(DateTime d) => _joursCourts[d.weekday - 1];

/// DÉCEMBRE 2026
String moisAnnee(DateTime d) => '${_mois[d.month - 1].toUpperCase()} ${d.year}';

String moisCourt(DateTime d) => _moisCourts[d.month - 1];

/// « il y a 5 min », « il y a 2 h », « hier », « il y a 3 j »
String ilYa(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'à l\'instant';
  if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'il y a ${diff.inHours} h';
  if (diff.inDays == 1) return 'hier';
  return 'il y a ${diff.inDays} j';
}

/// « Dans 1 h 20 », « En cours », « Terminée »
String compteARebours(DateTime debut, DateTime fin) {
  final now = DateTime.now();
  if (now.isAfter(fin)) return 'Appel en attente';
  if (now.isAfter(debut)) return 'En cours';
  final diff = debut.difference(now);
  final h = diff.inHours;
  final m = diff.inMinutes % 60;
  if (h == 0) return 'Dans $m min';
  return 'Dans $h h ${deux(m)}';
}

String pourcent(double v) => '${(v * 100).round()}%';
