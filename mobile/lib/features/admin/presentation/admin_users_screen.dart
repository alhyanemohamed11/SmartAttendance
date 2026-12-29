import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/models/models.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart' show apiClientProvider;
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../../auth/application/auth_controller.dart' show authControllerProvider;
import '../application/admin_providers.dart';
import '../application/gestion_providers.dart' show professeursProvider;
import 'gestion_widgets.dart' show confirmerAction;

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  Role _role = Role.etudiant;
  String _query = '';
  bool _enCours = false;

  bool _peutSupprimer(AppUser cible) {
    if (AppConfig.useMock) return false;
    final session = ref.read(authControllerProvider);
    return session.role == Role.admin && session.uid != cible.id;
  }

  Future<void> _supprimer(AppUser cible) async {
    if (_enCours || !_peutSupprimer(cible)) return;
    setState(() => _enCours = true);
    try {
      final accord = await confirmerAction(
        context,
        titre: 'Supprimer définitivement ?',
        message: '${cible.nomComplet}\n${cible.email}\n\n'
            'Le compte, le profil, les empreintes et les notifications '
            'seront effacés sans retour possible. Les dossiers scolaires '
            'liés bloquent cette suppression.',
        confirmer: 'Supprimer définitivement',
      );
      if (!mounted || !accord || !_peutSupprimer(cible)) return;
      final api = ref.read(apiClientProvider);
      final id = Uri.encodeComponent(cible.id);
      await api.delete('/api/utilisateurs/$id/definitif?confirmer=true');
      if (!mounted) return;
      ref.invalidate(comptesProvider);
      ref.invalidate(etudiantsProvider);
      ref.invalidate(professeursProvider);
      ref.invalidate(dashboardProvider);
      ref.invalidate(journalProvider);
      showToast(context, 'Compte supprimé pour ${cible.nomComplet}');
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isNetwork || e.statusCode == 404 || e.statusCode == 503) {
        ref.invalidate(comptesProvider);
      }
      showToast(
        context,
        e.isNetwork ? 'Connexion interrompue. Vérifiez la liste.' : e.message,
      );
    } catch (_) {
      if (mounted) showToast(context, 'Vérifiez la liste avant de réessayer.');
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final source = ref.watch(comptesProvider);
    if (source.isLoading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (source.hasError)
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              AppTopBar(title: 'Chargement impossible'),
              Text('${source.error}'),
              TextButton(
                onPressed: () => ref.invalidate(comptesProvider),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    final users = source.requireValue;
    final enroles =
        ref
            .watch(etudiantsProvider)
            .asData
            ?.value
            .where((e) => e.enroleVisage)
            .map((e) => e.id)
            .toSet() ??
        <String>{};
    final q = _query.toLowerCase();
    final list = users
        .where((u) => u.role == _role)
        .where(
          (u) =>
              q.isEmpty ||
              u.nomComplet.toLowerCase().contains(q) ||
              u.email.toLowerCase().contains(q),
        )
        .toList();
    int count(Role r) => users.where((u) => u.role == r).length;

    return Scaffold(
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 84),
        child: FloatingActionButton.extended(
          onPressed: () => context.push('/admin/utilisateurs/nouveau'),
          backgroundColor: AppColors.majorelle,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: Text(
            'Nouveau',
            style: AppText.body(
              15,
              weight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: PageTitle(
                  eyebrow: '${users.length} comptes',
                  title: 'Comptes',
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: FilterBar(
                children: [
                  FilterPill(
                    label: 'Étudiants',
                    count: count(Role.etudiant),
                    selected: _role == Role.etudiant,
                    onTap: () => setState(() => _role = Role.etudiant),
                  ),
                  FilterPill(
                    label: 'Professeurs',
                    count: count(Role.professeur),
                    selected: _role == Role.professeur,
                    onTap: () => setState(() => _role = Role.professeur),
                  ),
                  FilterPill(
                    label: 'Admins',
                    count: count(Role.admin),
                    selected: _role == Role.admin,
                    onTap: () => setState(() => _role = Role.admin),
                  ),
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: AppTextField(
                  label: 'Rechercher',
                  hint: 'Nom ou email',
                  icon: Icons.search_rounded,
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
            ),
            if (list.isEmpty)
              const SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.person_search_rounded,
                  title: 'Aucun compte',
                  message: 'Aucun utilisateur ne correspond.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 180),
                sliver: SliverList.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _UserTile(
                    user: list[i],
                    onSupprimer: !_enCours && _peutSupprimer(list[i])
                        ? () => _supprimer(list[i])
                        : null,
                    enrole: enroles.contains(list[i].id),
                    enroleVoix: list[i].enroleVoix ?? false,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({
    required this.user,
    required this.enrole,
    required this.enroleVoix,
    required this.onSupprimer,
  });

  final VoidCallback? onSupprimer;

  final AppUser user;
  final bool enrole;
  final bool enroleVoix;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(12),
      radius: 18,
      onTap: user.role == Role.etudiant && !enrole
          ? () => context.push('/admin/enrolement/${user.id}')
          : () => showToast(
              context,
              user.email,
              icon: Icons.alternate_email_rounded,
            ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              InitialsAvatar(
                initiales: user.initiales,
                index: user.avatarIndex,
                size: 44,
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: user.actif ? AppColors.palm : AppColors.inkMuted,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.paper, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.nomComplet,
                  style: AppText.body(15, weight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  user.actif ? user.detail : '${user.detail} · désactivé',
                  style: AppText.body(12.5, color: AppColors.inkSoft),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (user.role == Role.etudiant)
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                enrole
                    ? const StatusChip(
                        label: 'Enrôlé',
                        fg: AppColors.palm,
                        bg: AppColors.palmSoft,
                        icon: Icons.face_rounded,
                        dense: true,
                      )
                    : const StatusChip(
                        label: 'À enrôler',
                        fg: AppColors.saffronDark,
                        bg: AppColors.saffronSoft,
                        icon: Icons.face_retouching_natural_rounded,
                        dense: true,
                      ),
                if (user.actif)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () =>
                        context.push('/admin/enrolement-voix/${user.id}'),
                    icon: Icon(
                      Icons.mic,
                      size: 16,
                      color: enroleVoix ? AppColors.palm : AppColors.majorelle,
                    ),
                    label: Text(
                      enroleVoix ? 'Voix · enrôlée' : 'Voix · à enrôler',
                      style: AppText.body(
                        10,
                        color: enroleVoix ? AppColors.palm : AppColors.inkSoft,
                      ),
                    ),
                  ),
              ],
            )
          else if (onSupprimer == null)
            const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
          if (onSupprimer != null)
            IconButton(
              tooltip: 'Supprimer définitivement le compte de ${user.nomComplet}',
              icon: const Icon(Icons.delete_outline_rounded),
              color: AppColors.terracotta,
              onPressed: onSupprimer,
            ),
        ],
      ),
    );
  }
}
