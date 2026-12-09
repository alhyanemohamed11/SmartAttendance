import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../data/admin_repository.dart';

final adminRepositoryProvider = Provider<AdminRepository>((ref) => FakeAdminRepository());

final dashboardProvider = FutureProvider<DashboardStats>(
  (ref) => ref.watch(adminRepositoryProvider).dashboard(),
);

// ---------------------------------------------------------------- Comptes
class UtilisateursController extends Notifier<List<AppUser>> {
  @override
  List<AppUser> build() => ref.read(adminRepositoryProvider).utilisateurs();

  void ajouter(AppUser u) => state = [u, ...state];
}

final utilisateursProvider =
    NotifierProvider<UtilisateursController, List<AppUser>>(UtilisateursController.new);

// ------------------------------------------------------------- Enrôlement
class EnrolementController extends Notifier<Set<String>> {
  @override
  Set<String> build() => ref.read(adminRepositoryProvider).etudiantsEnroles();

  void enroler(String etudiantId) => state = {...state, etudiantId};
}

final enrolementProvider = NotifierProvider<EnrolementController, Set<String>>(EnrolementController.new);

// ------------------------------------------------------------ Réclamations
class ReclamationsController extends Notifier<List<Reclamation>> {
  @override
  List<Reclamation> build() => ref.read(adminRepositoryProvider).reclamations();

  void repondre(String id, ReclamationStatut statut, String reponse) {
    state = [
      for (final r in state)
        if (r.id == id) r.copyWith(statut: statut, reponse: reponse) else r,
    ];
  }
}

final reclamationsProvider =
    NotifierProvider<ReclamationsController, List<Reclamation>>(ReclamationsController.new);

// --------------------------------------------------------- Paramètres IA
class Seuils {
  const Seuils({this.bas = 0.90, this.haut = 1.10});

  /// Distance ≤ bas → présent proposé.
  final double bas;

  /// bas < distance ≤ haut → à vérifier ; au-delà → non reconnu.
  final double haut;

  Seuils copyWith({double? bas, double? haut}) => Seuils(bas: bas ?? this.bas, haut: haut ?? this.haut);
}

class SeuilsController extends Notifier<Seuils> {
  @override
  Seuils build() => const Seuils();

  void setBas(double v) => state = state.copyWith(bas: v, haut: v + 0.05 > state.haut ? v + 0.05 : state.haut);

  void setHaut(double v) => state = state.copyWith(haut: v, bas: v - 0.05 < state.bas ? v - 0.05 : state.bas);

  void reinitialiser() => state = const Seuils();
}

final seuilsProvider = NotifierProvider<SeuilsController, Seuils>(SeuilsController.new);
