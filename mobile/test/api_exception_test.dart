import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/network/api_exception.dart';

DioException _error(DioExceptionType type, {int? status, Object? data}) {
  final request = RequestOptions(path: '/api/test');
  return DioException(
    requestOptions: request,
    type: type,
    response: status == null
        ? null
        : Response<dynamic>(
            requestOptions: request,
            statusCode: status,
            data: data,
          ),
  );
}

void main() {
  group('ApiException.fromDio', () {
    test('lit le format uniforme {code, message}', () {
      final e = ApiException.fromDio(
        _error(
          DioExceptionType.badResponse,
          status: 409,
          data: {
            'code': 'seance_deja_validee',
            'message': 'L\u2019appel est d\u00e9j\u00e0 valid\u00e9.',
          },
        ),
      );
      expect(e.code, 'seance_deja_validee');
      expect(e.statusCode, 409);
      expect(e.message, contains('valid\u00e9'));
      expect(e.isUnauthorized, isFalse);
    });

    test('401 est reconnu comme non authentifi\u00e9', () {
      final e = ApiException.fromDio(
        _error(
          DioExceptionType.badResponse,
          status: 401,
          data: {'code': 'token_expire', 'message': 'Jeton expir\u00e9.'},
        ),
      );
      expect(e.isUnauthorized, isTrue);
    });

    test('503 IA indisponible d\u00e9clenche le repli manuel', () {
      final e = ApiException.fromDio(
        _error(
          DioExceptionType.badResponse,
          status: 503,
          data: {
            'code': 'service_ia_indisponible',
            'message': 'Utilisez l\u2019appel manuel.',
          },
        ),
      );
      expect(e.isIaUnavailable, isTrue);
    });

    test('d\u00e9lai d\u00e9pass\u00e9 et r\u00e9seau sont des erreurs r\u00e9seau', () {
      final timeout = ApiException.fromDio(
        _error(DioExceptionType.receiveTimeout),
      );
      final offline = ApiException.fromDio(
        _error(DioExceptionType.connectionError),
      );
      expect(timeout.code, 'delai_depasse');
      expect(timeout.isNetwork, isTrue);
      expect(offline.code, 'reseau_indisponible');
      expect(offline.isNetwork, isTrue);
    });

    test('r\u00e9ponse sans corps JSON : message par d\u00e9faut', () {
      final e = ApiException.fromDio(
        _error(DioExceptionType.badResponse, status: 404, data: 'Not Found'),
      );
      expect(e.code, 'erreur_http_404');
      expect(e.message, 'Ressource introuvable.');
    });
  });
}
