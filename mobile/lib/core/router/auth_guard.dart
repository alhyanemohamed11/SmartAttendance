import '../../features/auth/application/auth_controller.dart';
import '../models/models.dart';

/// Règle de redirection de go_router, isolée pour pouvoir être testée.
///
/// - Session inconnue (démarrage) : tout passe par `/splash`.
/// - Non connecté : seulement `/login`.
/// - Connecté : uniquement l'espace de son rôle (`role.home`) ; `/splash` et
///   `/login` renvoient vers cet espace.
///
/// Cette garde améliore la navigation ; l'autorisation réelle est toujours
/// vérifiée par FastAPI.
String? authRedirect({
  required AuthStatus status,
  required Role? role,
  required String location,
}) {
  switch (status) {
    case AuthStatus.unknown:
      return location == '/splash' ? null : '/splash';
    case AuthStatus.unauthenticated:
      return location == '/login' ? null : '/login';
    case AuthStatus.authenticated:
      if (role == null) return '/login';
      final home = role.home;
      if (location == '/splash' || location == '/login') return home;
      if (location != home && !location.startsWith('$home/')) return home;
      return null;
  }
}
