import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';
import '../../../core/providers.dart';
import '../data/admin_repository.dart';
import '../data/api_admin_repository.dart';

/// `USE_MOCK=true` : données fictives en mémoire. Sinon : API FastAPI.
final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  if (AppConfig.useMock) return FakeAdminRepository();
  return ApiAdminRepository(ref.watch(apiClientProvider));
});

final dashboardProvider = FutureProvider<DashboardStats>(
  (ref) => ref.watch(adminRepositoryProvider).dashboard(),
);

// ------------------------------------------- Données API (rechargées à l'ouverture)

/// Comptes (tous rôles confondus).
final comptesProvider = FutureProvider.autoDispose<List<AppUser>>(
  (ref) => ref.watch(adminRepositoryProvider).comptes(),
);

/// Étudiants avec leur statut d'enrôlement.
final etudiantsProvider = FutureProvider.autoDispose<List<Etudiant>>(
  (ref) => ref.watch(adminRepositoryProvider).etudiants(),
);

/// Réclamations de tous les étudiants.
final reclamationsListeProvider = FutureProvider.autoDispose<List<Reclamation>>(
  (ref) => ref.watch(adminRepositoryProvider).listeReclamations(),
);

/// Journal d'activité.
final journalProvider = FutureProvider.autoDispose<List<JournalEntry>>(
  (ref) => ref.watch(adminRepositoryProvider).journal(),
);

/// Seuils et réglages (visage, voix, fusion, absences).
final parametresProvider = FutureProvider.autoDispose<Parametres>(
  (ref) => ref.watch(adminRepositoryProvider).parametres(),
);

// ------------------------------------------------------------- Enrôlement

/// Étudiants enrôlés pendant la session (démonstration `USE_MOCK=true`).
///
/// La source de vérité reste `Etudiant.enroleVisage` (renvoyé par l'API) ;
/// ce complément permet à la démo d'afficher immédiatement un enrôlement
/// sans attendre le rechargement de la liste.
class EnrolesSessionController extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void enroler(String etudiantId) => state = {...state, etudiantId};
}

final enrolesSessionProvider =
    NotifierProvider<EnrolesSessionController, Set<String>>(
      EnrolesSessionController.new,
    );
