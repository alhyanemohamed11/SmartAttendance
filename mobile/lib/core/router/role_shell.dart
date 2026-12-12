import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/application/admin_providers.dart';
import '../../features/etudiant/application/etudiant_providers.dart';
import '../models/models.dart';
import '../widgets/pill_nav_bar.dart';

/// Coquille commune à chaque espace : contenu + barre de navigation flottante.
class RoleShell extends ConsumerWidget {
  const RoleShell({
    super.key,
    required this.role,
    required this.location,
    required this.child,
  });

  final Role role;
  final String location;
  final Widget child;

  static List<NavItem> itemsFor(Role role) => switch (role) {
    Role.professeur => const [
      NavItem('Accueil', Icons.home_rounded, '/prof'),
      NavItem('Séances', Icons.event_note_rounded, '/prof/seances'),
      NavItem('Historique', Icons.history_rounded, '/prof/historique'),
      NavItem('Profil', Icons.person_rounded, '/prof/profil'),
    ],
    Role.admin => const [
      NavItem('Accueil', Icons.space_dashboard_rounded, '/admin'),
      NavItem('Comptes', Icons.group_rounded, '/admin/utilisateurs'),
      NavItem(
        'Enrôler',
        Icons.face_retouching_natural_rounded,
        '/admin/enrolement',
      ),
      NavItem(
        'Réclam.',
        Icons.mark_email_unread_rounded,
        '/admin/reclamations',
      ),
      NavItem('Plus', Icons.grid_view_rounded, '/admin/plus'),
    ],
    Role.etudiant => const [
      NavItem('Accueil', Icons.home_rounded, '/etudiant'),
      NavItem('Absences', Icons.event_busy_rounded, '/etudiant/absences'),
      NavItem(
        'Alertes',
        Icons.notifications_rounded,
        '/etudiant/notifications',
      ),
      NavItem('Profil', Icons.person_rounded, '/etudiant/profil'),
    ],
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = itemsFor(role);
    var index = 0;
    for (var i = items.length - 1; i > 0; i--) {
      if (location.startsWith(items[i].path)) {
        index = i;
        break;
      }
    }

    final badges = <int>{};
    if (role == Role.etudiant && ref.watch(nonLuesProvider) > 0) badges.add(2);
    // Badge « réclamations en attente » : données de l'API (ou du mode
    // fictif), jamais bloquant si la liste n'est pas encore chargée.
    if (role == Role.admin &&
        (ref
                .watch(reclamationsListeProvider)
                .asData
                ?.value
                .any((r) => r.statut == ReclamationStatut.enAttente) ??
            false)) {
      badges.add(3);
    }

    return Scaffold(
      extendBody: true,
      body: child,
      bottomNavigationBar: PillNavBar(
        items: items,
        currentIndex: index,
        badges: badges,
        onTap: (i) {
          if (i == index) return;
          HapticFeedback.selectionClick();
          context.go(items[i].path);
        },
      ),
    );
  }
}
