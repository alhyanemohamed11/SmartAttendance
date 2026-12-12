import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/zellige.dart';
import '../../auth/application/auth_controller.dart';
import '../application/admin_providers.dart';
import '../data/admin_repository.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    final async = ref.watch(dashboardProvider);
    final enAttente = async.asData?.value.reclamationsEnAttente ?? 0;
    final enroles = async.asData?.value.totalEnroles ?? 0;
    final totalEnrolement =
        async.asData?.value.enrolement.fold<int>(
          0,
          (sum, g) => sum + g.total,
        ) ??
        0;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.majorelle,
          onRefresh: () => ref.refresh(dashboardProvider.future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 130),
            children: [
              PageTitle(
                eyebrow: jourLong(DateTime.now()),
                title: 'Tableau\nde bord',
                trailing: GestureDetector(
                  onTap: () => context.push('/admin/profil'),
                  child: InitialsAvatar(
                    initiales: user?.initiales ?? 'A',
                    index: user?.avatarIndex ?? 0,
                    size: 48,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              async.when(
                loading: () => const Column(
                  children: [
                    SkeletonBox(height: 200, radius: 28),
                    SizedBox(height: 14),
                    SkeletonList(count: 3, height: 110),
                  ],
                ),
                error: (e, _) => EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Erreur',
                  message: '$e',
                ),
                data: (d) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _GlobalHero(stats: d),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: StatTile(
                            value: '${d.etudiants}',
                            label: 'Étudiants',
                            icon: Icons.school_outlined,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: StatTile(
                            value: '${d.professeurs}',
                            label: 'Professeurs',
                            icon: Icons.co_present_outlined,
                            accent: AppColors.palm,
                            accentSoft: AppColors.palmSoft,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: StatTile(
                            value: '${d.seancesSemaine}',
                            label: 'Séances cette semaine',
                            icon: Icons.event_available_outlined,
                            accent: AppColors.saffronDark,
                            accentSoft: AppColors.saffronSoft,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => context.go('/admin/reclamations'),
                            child: StatTile(
                              value: '$enAttente',
                              label: 'Réclamations en attente',
                              icon: Icons.mark_email_unread_outlined,
                              accent: AppColors.terracotta,
                              accentSoft: AppColors.terracottaSoft,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Panel(
                      onTap: () => context.go('/admin/enrolement'),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.majorelleSoft,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.face_retouching_natural_rounded,
                              color: AppColors.majorelle,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Enrôlement SIT2 – G1',
                                  style: AppText.body(
                                    15,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SlimProgress(
                                  value: totalEnrolement == 0
                                      ? 0.0
                                      : enroles / totalEnrolement,
                                  height: 6,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Text(
                            '$enroles/$totalEnrolement',
                            style: AppText.mono(
                              14,
                              color: AppColors.ink,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SectionTitle('Groupes à surveiller'),
                    Panel(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Column(
                        children: [
                          for (final g in d.groupes) _GroupRow(groupe: g),
                        ],
                      ),
                    ),
                    const SectionTitle('Journal d\'activité'),
                    for (final j in d.journal) _JournalRow(entry: j),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlobalHero extends StatelessWidget {
  const _GlobalHero({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    const jours = ['L', 'M', 'M', 'J', 'V', 'S'];
    final max = stats.tauxSemaine.reduce((a, b) => a > b ? a : b);
    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PRÉSENCE GLOBALE',
            style: AppText.eyebrow(color: AppColors.saffron),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AttendanceRing(
                value: stats.tauxGlobal,
                size: 104,
                stroke: 11,
                track: Colors.white.fade(0.15),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      pourcent(stats.tauxGlobal),
                      style: AppText.display(26, color: Colors.white),
                    ),
                    Text(
                      'semestre',
                      style: AppText.body(10.5, color: Colors.white60),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: SizedBox(
                  height: 104,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < stats.tauxSemaine.length; i++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TweenAnimationBuilder<double>(
                                  tween: Tween<double>(
                                    begin: 0,
                                    end: stats.tauxSemaine[i],
                                  ),
                                  duration: Duration(
                                    milliseconds: 700 + i * 120,
                                  ),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, v, _) => Container(
                                    height:
                                        74 *
                                        ((v - 0.6) / 0.4)
                                            .clamp(0.05, 1.0)
                                            .toDouble(),
                                    decoration: BoxDecoration(
                                      color: stats.tauxSemaine[i] == max
                                          ? AppColors.saffron
                                          : Colors.white.fade(0.28),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  jours[i],
                                  style: AppText.mono(
                                    10.5,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({required this.groupe});

  final GroupeStat groupe;

  @override
  Widget build(BuildContext context) {
    final t = groupe.taux;
    final color = t >= 0.9
        ? AppColors.palm
        : (t >= 0.82 ? AppColors.saffronDark : AppColors.terracotta);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: groupe.libelle,
                        style: AppText.body(14.5, weight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: '  ${groupe.filiere}',
                        style: AppText.body(12, color: AppColors.inkMuted),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (t < 0.82) ...[
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 16,
                  color: AppColors.terracotta,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                pourcent(t),
                style: AppText.mono(13, color: color, weight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SlimProgress(value: t, color: color, height: 6),
        ],
      ),
    );
  }
}

class _JournalRow extends StatelessWidget {
  const _JournalRow({required this.entry});

  final JournalEntry entry;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (entry.type) {
      JournalType.validation => (Icons.task_alt_rounded, AppColors.palm),
      JournalType.enrolement => (Icons.face_rounded, AppColors.majorelle),
      JournalType.compte => (
        Icons.person_add_alt_rounded,
        AppColors.saffronDark,
      ),
      JournalType.reclamation => (
        Icons.mark_email_unread_rounded,
        AppColors.terracotta,
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.fade(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.texte,
                  style: AppText.body(14, weight: FontWeight.w600, height: 1.3),
                ),
                const SizedBox(height: 2),
                Text(
                  ilYa(entry.date),
                  style: AppText.mono(11, color: AppColors.inkMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
