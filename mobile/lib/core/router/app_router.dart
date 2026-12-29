import '../../features/admin/presentation/enrolement_voix_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/admin_dashboard_screen.dart';
import '../../features/admin/presentation/admin_seances_screen.dart';
import '../../features/admin/presentation/affectation_form_screen.dart';
import '../../features/admin/presentation/filiere_form_screen.dart';
import '../../features/admin/presentation/groupe_form_screen.dart';
import '../../features/admin/presentation/module_form_screen.dart';
import '../../features/admin/presentation/seance_form_screen.dart';
import '../../features/admin/presentation/admin_plus_screen.dart';
import '../../features/admin/presentation/admin_users_screen.dart';
import '../../features/admin/presentation/enrolement_list_screen.dart';
import '../../features/admin/presentation/enrolement_screen.dart';
import '../../features/admin/presentation/groupes_modules_screen.dart';
import '../../features/admin/presentation/parametres_screen.dart';
import '../../features/admin/presentation/reclamation_detail_screen.dart';
import '../../features/admin/presentation/reclamations_screen.dart';
import '../../features/admin/presentation/user_form_screen.dart';
import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/profile_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/etudiant/presentation/absence_detail_screen.dart';
import '../../features/etudiant/presentation/absences_screen.dart';
import '../../features/etudiant/presentation/etudiant_home_screen.dart';
import '../../features/etudiant/presentation/notifications_screen.dart';
import '../../features/etudiant/presentation/reclamation_form_screen.dart';
import '../../features/prof/presentation/analyse_screen.dart';
import '../../features/prof/presentation/appel_voix_screen.dart';
import '../../features/prof/presentation/camera_screen.dart';
import '../../features/prof/presentation/confirmation_screen.dart';
import '../../features/prof/presentation/ia_indisponible_screen.dart';
import '../../features/prof/presentation/manual_call_screen.dart';
import '../../features/prof/presentation/mode_choice_screen.dart';
import '../../features/prof/presentation/prof_historique_screen.dart';
import '../../features/prof/presentation/prof_home_screen.dart';
import '../../features/prof/presentation/prof_seances_screen.dart';
import '../../features/prof/presentation/results_screen.dart';
import '../models/models.dart';
import 'auth_guard.dart';
import 'role_shell.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

NoTransitionPage<void> _tab(GoRouterState state, Widget child) =>
    NoTransitionPage<void>(key: state.pageKey, child: child);

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authControllerProvider);

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/splash',
    refreshListenable: auth,
    // Garde de session et de rôle (voir auth_guard.dart) : un utilisateur
    // ne sort jamais de son espace, même en modifiant l'URL.
    redirect: (context, state) => authRedirect(
      status: auth.status,
      role: auth.user?.role,
      location: state.matchedLocation,
    ),
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),

      // ------------------------------------------------------- Professeur
      ShellRoute(
        builder: (context, state, child) => RoleShell(
          role: Role.professeur,
          location: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/prof',
            pageBuilder: (context, state) =>
                _tab(state, const ProfHomeScreen()),
          ),
          GoRoute(
            path: '/prof/seances',
            pageBuilder: (context, state) =>
                _tab(state, const ProfSeancesScreen()),
          ),
          GoRoute(
            path: '/prof/historique',
            pageBuilder: (context, state) =>
                _tab(state, const ProfHistoriqueScreen()),
          ),
          GoRoute(
            path: '/prof/profil',
            pageBuilder: (context, state) => _tab(state, const ProfileScreen()),
          ),
        ],
      ),
      GoRoute(
        path: '/prof/appel/:id/mode',
        builder: (context, state) =>
            ModeChoiceScreen(seanceId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/prof/appel/:id/manuel',
        builder: (context, state) =>
            ManualCallScreen(seanceId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/prof/appel/:id/camera',
        builder: (context, state) =>
            CameraScreen(seanceId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/prof/appel/:id/voix',
        builder: (context, state) =>
            AppelVoixScreen(seanceId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/prof/appel/:id/analyse',
        builder: (context, state) =>
            AnalyseScreen(seanceId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/prof/appel/:id/resultats',
        builder: (context, state) =>
            ResultsScreen(seanceId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/prof/appel/:id/confirmation',
        builder: (context, state) =>
            ConfirmationScreen(seanceId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/prof/appel/:id/ia-indisponible',
        builder: (context, state) =>
            IaIndisponibleScreen(seanceId: state.pathParameters['id']!),
      ),

      // ---------------------------------------------------- Administrateur
      ShellRoute(
        builder: (context, state, child) =>
            RoleShell(role: Role.admin, location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/admin',
            pageBuilder: (context, state) =>
                _tab(state, const AdminDashboardScreen()),
          ),
          GoRoute(
            path: '/admin/utilisateurs',
            pageBuilder: (context, state) =>
                _tab(state, const AdminUsersScreen()),
          ),
          GoRoute(
            path: '/admin/enrolement',
            pageBuilder: (context, state) =>
                _tab(state, const EnrolementListScreen()),
          ),
          GoRoute(
            path: '/admin/reclamations',
            pageBuilder: (context, state) =>
                _tab(state, const AdminReclamationsScreen()),
          ),
          GoRoute(
            path: '/admin/plus',
            pageBuilder: (context, state) =>
                _tab(state, const AdminPlusScreen()),
          ),
        ],
      ),
      GoRoute(
        path: '/admin/utilisateurs/nouveau',
        builder: (context, state) => const UserFormScreen(),
      ),
      GoRoute(
        path: '/admin/enrolement/:id',
        builder: (context, state) =>
            EnrolementScreen(etudiantId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/admin/enrolement-voix/:id',
        builder: (context, state) =>
            EnrolementVoixScreen(etudiantId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/admin/reclamations/:id',
        builder: (context, state) =>
            ReclamationDetailScreen(reclamationId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/admin/groupes',
        builder: (context, state) => const GroupesModulesScreen(),
      ),
      GoRoute(
        path: '/admin/groupes/nouveau',
        builder: (context, state) => const GroupeFormScreen(),
      ),
      GoRoute(
        path: '/admin/filieres/nouvelle',
        builder: (context, state) => const FiliereFormScreen(),
      ),
      GoRoute(
        path: '/admin/modules/nouveau',
        builder: (context, state) => const ModuleFormScreen(),
      ),
      GoRoute(
        path: '/admin/affectations/nouvelle',
        builder: (context, state) => const AffectationFormScreen(),
      ),
      GoRoute(
        path: '/admin/seances',
        builder: (context, state) => const AdminSeancesScreen(),
      ),
      GoRoute(
        path: '/admin/seances/nouvelle',
        builder: (context, state) => const SeanceFormScreen(),
      ),
      GoRoute(
        path: '/admin/parametres',
        builder: (context, state) => const ParametresScreen(),
      ),
      GoRoute(
        path: '/admin/profil',
        builder: (context, state) => const ProfileScreen(showBack: true),
      ),

      // ---------------------------------------------------------- Étudiant
      ShellRoute(
        builder: (context, state, child) => RoleShell(
          role: Role.etudiant,
          location: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/etudiant',
            pageBuilder: (context, state) =>
                _tab(state, const EtudiantHomeScreen()),
          ),
          GoRoute(
            path: '/etudiant/absences',
            pageBuilder: (context, state) =>
                _tab(state, const AbsencesScreen()),
          ),
          GoRoute(
            path: '/etudiant/notifications',
            pageBuilder: (context, state) =>
                _tab(state, const NotificationsScreen()),
          ),
          GoRoute(
            path: '/etudiant/profil',
            pageBuilder: (context, state) => _tab(state, const ProfileScreen()),
          ),
        ],
      ),
      GoRoute(
        path: '/etudiant/absences/:id',
        builder: (context, state) =>
            AbsenceDetailScreen(absenceId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/etudiant/absences/:id/reclamation',
        builder: (context, state) =>
            ReclamationFormScreen(absenceId: state.pathParameters['id']!),
      ),
    ],
  );
});
