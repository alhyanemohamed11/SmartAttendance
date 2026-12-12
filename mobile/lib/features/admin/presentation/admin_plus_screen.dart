import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../../auth/application/auth_controller.dart';
import '../application/admin_providers.dart';

class AdminPlusScreen extends ConsumerWidget {
  const AdminPlusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seuils = ref.watch(parametresProvider).asData?.value;
    final tiles = [
      _Tile(
        icon: Icons.account_tree_outlined,
        title: 'Groupes & modules',
        subtitle: 'Filières, groupes, affectations',
        color: AppColors.majorelle,
        bg: AppColors.majorelleSoft,
        onTap: () => context.push('/admin/groupes'),
      ),
      _Tile(
        icon: Icons.event_note_rounded,
        title: 'Séances',
        subtitle: 'Planifier et suivre',
        color: AppColors.terracotta,
        bg: AppColors.terracottaSoft,
        onTap: () => context.push('/admin/seances'),
      ),
      _Tile(
        icon: Icons.tune_rounded,
        title: 'Paramètres IA',
        subtitle: seuils == null
            ? 'Seuils de décision'
            : 'Seuils ${seuils.seuilBas.toStringAsFixed(2)} / ${seuils.seuilHaut.toStringAsFixed(2)}',
        color: AppColors.saffronDark,
        bg: AppColors.saffronSoft,
        onTap: () => context.push('/admin/parametres'),
      ),
      _Tile(
        icon: Icons.person_outline_rounded,
        title: 'Mon profil',
        subtitle: 'Compte et sécurité',
        color: AppColors.palm,
        bg: AppColors.palmSoft,
        onTap: () => context.push('/admin/profil'),
      ),
      _Tile(
        icon: Icons.ios_share_rounded,
        title: 'Exporter',
        subtitle: 'Rapport de présences (CSV)',
        color: AppColors.slate,
        bg: AppColors.slateSoft,
        onTap: () => showToast(
          context,
          'Export CSV : semaine 5.',
          icon: Icons.ios_share_rounded,
        ),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 130),
          children: [
            const PageTitle(eyebrow: 'Administration', title: 'Plus'),
            const SizedBox(height: 20),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.95,
              children: tiles,
            ),
            const SizedBox(height: 18),
            Panel(
              onTap: () => ref.read(authControllerProvider).logout(),
              child: Row(
                children: [
                  const Icon(Icons.logout_rounded, color: AppColors.terracotta),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Se déconnecter',
                      style: AppText.body(
                        15,
                        weight: FontWeight.w700,
                        color: AppColors.terracotta,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.bg,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color bg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Panel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: color),
          ),
          const Spacer(),
          Text(title, style: AppText.display(18), maxLines: 2),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: AppText.body(12, color: AppColors.inkSoft),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
