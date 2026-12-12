import '../models/json_utils.dart';
import 'api_exception.dart';

const ApiException _reponseInvalide = ApiException(
  code: 'reponse_invalide',
  message: 'Réponse du serveur invalide.',
);

/// Vérifie qu'une réponse est un objet JSON et le renvoie typé.
///
/// Toute réponse inattendue devient une [ApiException] (`reponse_invalide`) :
/// les repositories n'exposent jamais d'erreur de typage brute aux écrans.
Map<String, dynamic> apiObject(dynamic json) {
  if (json is! Map) throw _reponseInvalide;
  return Map<String, dynamic>.from(json);
}

/// Décode un objet JSON avec [fromJson].
T apiParse<T>(dynamic json, T Function(Map<String, dynamic>) fromJson) {
  final objet = apiObject(json);
  try {
    return fromJson(objet);
  } on TypeError {
    throw _reponseInvalide;
  } on FormatException {
    throw _reponseInvalide;
  }
}

/// Décode un tableau JSON d'objets avec [fromJson].
List<T> apiList<T>(dynamic json, T Function(Map<String, dynamic>) fromJson) {
  if (json is! List) throw _reponseInvalide;
  try {
    return jsonList(json, fromJson);
  } on TypeError {
    throw _reponseInvalide;
  } on FormatException {
    throw _reponseInvalide;
  }
}

/// Date au format `YYYY-MM-DD` attendu par `GET /api/seances?date=`.
String apiDate(DateTime d) {
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-${deux(d.month)}-${deux(d.day)}';
}
