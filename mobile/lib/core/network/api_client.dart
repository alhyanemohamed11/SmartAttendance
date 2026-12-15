import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import 'api_exception.dart';
import 'auth_interceptor.dart';
import 'token_provider.dart';

/// Client HTTP unique de l'app (dio + intercepteur Bearer).
///
/// Chaque méthode renvoie le JSON décodé (`Map`, `List` ou `null`) et lève
/// une [ApiException] en cas d'erreur : les repositories n'ont jamais à
/// manipuler `DioException`.
class ApiClient {
  ApiClient({
  required TokenProvider tokenProvider,
  String? baseUrl,
  Dio? dio,
}) : _dio = dio ?? Dio(),
     _fixedBaseUrl = baseUrl {
    _dio.options
      ..baseUrl = baseUrl ?? AppConfig.apiBaseUrl
      ..connectTimeout = AppConfig.connectTimeout
      ..receiveTimeout = AppConfig.receiveTimeout
      ..sendTimeout = AppConfig.receiveTimeout
      ..headers = {'Accept': 'application/json'};

    _dio.interceptors.add(
      AuthInterceptor(
        tokenProvider: tokenProvider,
        dio: _dio,
        onUnauthorized: () {
          if (!_sessionExpired.isClosed) _sessionExpired.add(null);
        },
      ),
    );
    if (kDebugMode) {
      // Sans en-têtes ni corps : le jeton ne doit jamais apparaître dans les logs.
      _dio.interceptors.add(
        LogInterceptor(
          requestHeader: false,
          requestBody: false,
          responseHeader: false,
          responseBody: false,
          logPrint: (o) => debugPrint('[api] $o'),
        ),
      );
    }
  }

  final Dio _dio;
  final String? _fixedBaseUrl;
  final StreamController<void> _sessionExpired =
      StreamController<void>.broadcast();

  /// Émet quand la session n'est plus valable (401 persistant après
  /// renouvellement du jeton). `AuthController` s'y abonne pour déconnecter.
  Stream<void> get onSessionExpired => _sessionExpired.stream;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => _dio.get<dynamic>(path, queryParameters: _clean(query)));

  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
  }) => _send(
    () => _dio.post<dynamic>(path, data: body, queryParameters: _clean(query)),
  );

  Future<dynamic> put(String path, {Object? body}) =>
      _send(() => _dio.put<dynamic>(path, data: body));

  Future<dynamic> patch(String path, {Object? body}) =>
      _send(() => _dio.patch<dynamic>(path, data: body));

  Future<dynamic> delete(String path) =>
      _send(() => _dio.delete<dynamic>(path));

  /// Envoi `multipart/form-data` vers un endpoint IA (délai de 30 s).
  Future<dynamic> postMultipart(
    String path, {
    required FormData formData,
    Duration? timeout,
  }) {
    final t = timeout ?? AppConfig.iaTimeout;
    return _send(
      () => _dio.post<dynamic>(
        path,
        data: formData,
        options: Options(
          sendTimeout: t,
          receiveTimeout: t,
          contentType: 'multipart/form-data',
        ),
      ),
    );
  }

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
  try {
    // Actualiser l'adresse du serveur avant chaque requête.
    _dio.options.baseUrl = _fixedBaseUrl ?? AppConfig.apiBaseUrl;

    final response = await call();
    return response.data;
  } on DioException catch (e) {
    throw ApiException.fromDio(e);
  }
}

  /// Retire les paramètres nuls ou vides pour ne pas envoyer `?q=&role=`.
  Map<String, dynamic>? _clean(Map<String, dynamic>? query) {
    if (query == null) return null;
    final cleaned = <String, dynamic>{
      for (final e in query.entries)
        if (e.value != null && e.value.toString().isNotEmpty) e.key: e.value,
    };
    return cleaned.isEmpty ? null : cleaned;
  }

  void dispose() {
    _sessionExpired.close();
    _dio.close();
  }
}
