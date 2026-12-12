import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/models/models.dart';
import '../../../core/providers.dart';
import '../data/api_gestion_repository.dart';
import '../data/fake_gestion_repository.dart';
import '../data/gestion_repository.dart';

/// `USE_MOCK=true` : gestion fictive en mémoire. Sinon : API FastAPI.
final gestionRepositoryProvider = Provider<GestionRepository>((ref) {
  if (AppConfig.useMock) return FakeGestionRepository();
  return ApiGestionRepository(ref.watch(apiClientProvider));
});

// Listes rechargées à chaque ouverture d'écran (autoDispose) ; après une
// création, le formulaire invalide le provider concerné.

final filieresProvider = FutureProvider.autoDispose<List<Filiere>>(
  (ref) => ref.watch(gestionRepositoryProvider).filieres(),
);

final groupesProvider = FutureProvider.autoDispose<List<Groupe>>(
  (ref) => ref.watch(gestionRepositoryProvider).groupes(),
);

final modulesProvider = FutureProvider.autoDispose<List<ModuleInfo>>(
  (ref) => ref.watch(gestionRepositoryProvider).modules(),
);

final affectationsProvider = FutureProvider.autoDispose<List<Affectation>>(
  (ref) => ref.watch(gestionRepositoryProvider).affectations(),
);

final professeursProvider = FutureProvider.autoDispose<List<AppUser>>(
  (ref) => ref.watch(gestionRepositoryProvider).professeurs(),
);

/// Toutes les séances (vue administrateur).
final seancesAdminProvider = FutureProvider.autoDispose<List<Seance>>(
  (ref) => ref.watch(gestionRepositoryProvider).seances(),
);
