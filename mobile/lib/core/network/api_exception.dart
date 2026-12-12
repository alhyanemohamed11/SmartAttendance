import 'package:dio/dio.dart';

/// Erreur d'API normalisée : `{code, message}` renvoyé par FastAPI
/// (voir `docs/CONTRAT_API.md` §1.1) ou erreur réseau locale.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
  });

  /// Code machine : `seance_deja_validee`, `acces_refuse`, `delai_depasse`…
  final String code;

  /// Message prêt à être affiché à l'utilisateur (français).
  final String message;

  /// Statut HTTP, `null` si la requête n'a pas atteint le serveur.
  final int? statusCode;

  /// Jeton absent, invalide ou expiré : il faut se reconnecter.
  bool get isUnauthorized => statusCode == 401;

  /// Le moteur IA est indisponible : basculer vers l'appel manuel.
  bool get isIaUnavailable =>
      statusCode == 503 || code == 'service_ia_indisponible';

  /// Pas de réseau, serveur injoignable ou délai dépassé.
  bool get isNetwork =>
      code == 'reseau_indisponible' || code == 'delai_depasse';

  /// Construit l'erreur à partir d'une `DioException`.
  factory ApiException.fromDio(DioException e) {
    // `transformTimeout` n'existe que dans les versions récentes de dio :
    // on le teste par son nom pour compiler avec toutes les versions.
    if (e.type.name == 'transformTimeout') {
      return const ApiException(
        code: 'delai_depasse',
        message: 'Le serveur met trop de temps à répondre. Réessayez.',
      );
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException(
          code: 'delai_depasse',
          message: 'Le serveur met trop de temps à répondre. Réessayez.',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          code: 'reseau_indisponible',
          message: 'Serveur injoignable. Vérifiez votre connexion.',
        );
      case DioExceptionType.cancel:
        return const ApiException(
          code: 'requete_annulee',
          message: 'Requête annulée.',
        );
      case DioExceptionType.badCertificate:
        return const ApiException(
          code: 'certificat_invalide',
          message: 'Connexion non sécurisée refusée.',
        );
      default:
        // badResponse, unknown et tout type ajouté par une version future.
        break;
    }

    final status = e.response?.statusCode;
    final data = e.response?.data;
    if (data is Map && data['code'] is String) {
      return ApiException(
        code: data['code'] as String,
        message: (data['message'] as String?) ?? _defaultMessage(status),
        statusCode: status,
      );
    }
    if (status == null) {
      return const ApiException(
        code: 'reseau_indisponible',
        message: 'Serveur injoignable. Vérifiez votre connexion.',
      );
    }
    return ApiException(
      code: 'erreur_http_$status',
      message: _defaultMessage(status),
      statusCode: status,
    );
  }

  static String _defaultMessage(int? status) {
    switch (status) {
      case 401:
        return 'Session expirée. Reconnectez-vous.';
      case 403:
        return 'Accès refusé.';
      case 404:
        return 'Ressource introuvable.';
      case 503:
        return 'Service momentanément indisponible.';
      default:
        return 'Une erreur est survenue. Réessayez.';
    }
  }

  @override
  String toString() => 'ApiException($statusCode, $code): $message';
}
