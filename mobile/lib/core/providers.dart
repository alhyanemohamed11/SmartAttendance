import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config/app_config.dart';
import 'network/api_client.dart';
import 'network/token_provider.dart';
import 'storage/secure_store.dart';

/// Stockage chiffré (dernier email, dernier jeton).
final secureStoreProvider = Provider<SecureStore>((ref) => SecureStore());

/// Source du jeton Bearer : Firebase, ou un jeton factice en mode `USE_MOCK`.
final tokenSourceProvider = Provider<TokenProvider>((ref) {
  if (AppConfig.useMock) return const MockTokenProvider();
  return FirebaseTokenProvider(ref.watch(secureStoreProvider));
});

/// Client HTTP partagé par tous les repositories.
final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(tokenProvider: ref.watch(tokenSourceProvider));
  ref.onDispose(client.dispose);
  return client;
});
