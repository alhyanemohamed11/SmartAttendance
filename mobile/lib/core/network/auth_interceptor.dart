import 'package:dio/dio.dart';

import 'token_provider.dart';

/// Ajoute `Authorization: Bearer <jeton>` à chaque requête.
///
/// Sur un 401, redemande **une seule fois** un jeton frais à Firebase et
/// rejoue la requête. Si le 401 persiste, appelle [onUnauthorized]
/// (l'app renvoie alors l'utilisateur vers la connexion).
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this.tokenProvider,
    required this.dio,
    required this.onUnauthorized,
  });

  final TokenProvider tokenProvider;
  final Dio dio;
  final void Function() onUnauthorized;

  /// À mettre dans `Options(extra: {AuthInterceptor.skipAuth: true})` pour
  /// une route publique.
  static const String skipAuth = 'skipAuth';
  static const String _retried = 'authRetried';

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[skipAuth] != true) {
      final token = await tokenProvider.getToken();
      if (token != null) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    final is401 = err.response?.statusCode == 401;
    if (!is401 || request.extra[skipAuth] == true) {
      return handler.next(err);
    }
    if (request.extra[_retried] == true) {
      onUnauthorized();
      return handler.next(err);
    }

    final fresh = await tokenProvider.getToken(forceRefresh: true);
    if (fresh == null) {
      onUnauthorized();
      return handler.next(err);
    }

    request.extra[_retried] = true;
    request.headers['Authorization'] = 'Bearer $fresh';
    // Un FormData ne peut être envoyé qu'une fois : on en rejoue une copie.
    final body = request.data;
    if (body is FormData) {
      request.data = body.clone();
    }
    try {
      final response = await dio.fetch<dynamic>(request);
      handler.resolve(response);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) onUnauthorized();
      handler.next(e);
    }
  }
}
