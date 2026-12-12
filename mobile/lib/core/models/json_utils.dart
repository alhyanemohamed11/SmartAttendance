/// Petits utilitaires de lecture JSON, tolérants aux champs absents.
///
/// Les dates de l'API sont en ISO 8601 UTC (`2026-12-11T08:30:00Z`) ;
/// elles sont converties en heure locale de l'appareil pour l'affichage.
library;

DateTime jsonDate(Object? v) => DateTime.parse(v as String).toLocal();

DateTime? jsonDateOrNull(Object? v) => v == null ? null : jsonDate(v);

String jsonStr(Object? v, [String defaut = '']) => v is String ? v : defaut;

String? jsonStrOrNull(Object? v) => v is String ? v : null;

int jsonInt(Object? v, [int defaut = 0]) => v is num ? v.toInt() : defaut;

int? jsonIntOrNull(Object? v) => v is num ? v.toInt() : null;

double jsonDouble(Object? v, [double defaut = 0]) =>
    v is num ? v.toDouble() : defaut;

double? jsonDoubleOrNull(Object? v) => v is num ? v.toDouble() : null;

bool jsonBool(Object? v, [bool defaut = false]) => v is bool ? v : defaut;

bool? jsonBoolOrNull(Object? v) => v is bool ? v : null;

/// Décode une liste d'objets JSON avec [fromJson]. `null` donne `[]`.
List<T> jsonList<T>(Object? v, T Function(Map<String, dynamic>) fromJson) {
  if (v is! List) return <T>[];
  return [for (final e in v) fromJson(e as Map<String, dynamic>)];
}
