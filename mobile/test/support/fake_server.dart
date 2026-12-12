import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:smart_attendance/core/network/api_client.dart';
import 'package:smart_attendance/core/network/token_provider.dart';

/// Réponse programmée d'un faux serveur.
class Reponse {
  const Reponse(this.statut, [this.corps]);

  final int statut;
  final Object? corps;
}

/// Faux serveur HTTP pour tester les repositories API sans réseau.
///
/// Les réponses sont indexées par `"MÉTHODE /chemin"` (sans la requête).
/// Toutes les requêtes reçues sont conservées dans [requetes].
class FauxServeur implements HttpClientAdapter {
  FauxServeur(this._reponses);

  final Map<String, Reponse> _reponses;
  final List<RequestOptions> requetes = [];

  RequestOptions get derniere => requetes.last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requetes.add(options);
    final reponse =
        _reponses['${options.method} ${options.path}'] ??
        const Reponse(404, {'code': 'introuvable', 'message': 'Introuvable.'});
    return ResponseBody.fromString(
      reponse.corps == null ? '' : jsonEncode(reponse.corps),
      reponse.statut,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Client API branché sur un [FauxServeur].
ApiClient clientPour(FauxServeur serveur) => ApiClient(
  tokenProvider: const MockTokenProvider(),
  baseUrl: 'http://test.local',
  dio: Dio()..httpClientAdapter = serveur,
);
