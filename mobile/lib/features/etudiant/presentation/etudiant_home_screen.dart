import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/session_ticket.dart';
import '../../../core/widgets/zellige.dart';
import '../../auth/application/auth_controller.dart';
import '../application/etudiant_providers.dart';

class EtudiantHomeScreen extends ConsumerWidget {
  const EtudiantHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    final asyncData = ref.watch(accueilEtudiantProvider);
    if (asyncData.isLoading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (asyncData.hasError)
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => ref.invalidate(accueilEtudiantProvider),
            child: const Text('Erreur de chargement — Réessayer'),
          ),
        ),
      );
    final accueil = asyncData.requireValue;
    final statsAsync = ref.watch(accueilEtudiantProvider);
    final notifs =
        ref.watch(mesNotificationsProvider).asData?.value ??
        <AppNotification>[];
    final nonLues = accueil.nonLues;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 130),
          children: [
            PageTitle(
              eyebrow: accueil.groupe,
              title: 'Salut ${user?.prenom ?? ''} 👋',
              trailing: RoundIconButton(
                icon: Icons.notifications_none_rounded,
                badge: nonLues > 0,
                onTap: () => context.go('/etudiant/notifications'),
              ),
            ),
            const SizedBox(height: 22),
            statsAsync.when(
              loading: () => const Column(
                children: [
                  SkeletonBox(height: 230, radius: 28),
                  SizedBox(height: 14),
                  SkeletonBox(height: 140),
                ],
              ),
              error: (e, _) => EmptyState(
                icon: Icons.cloud_off_rounded,
                title: 'Erreur',
                message: '$e',
              ),
              data: (data) {
                final stats = data.statsModules;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _AssiduiteHero(
                      assiduite: data.assiduite,
                      absences: data.absences,
                      serie: data.serie,
                      semaine: data.semaine.take(6).toList(),
                    ),
                    const SectionTitle('Prochaine séance'),
                    if (data.prochaineSeance != null)
                      SessionTicket(
                        seance: data.prochaineSeance!,
                        highlight: true,
                      )
                    else
                      const Text('Aucune séance prévue'),
                    SectionTitle('Par module', action: 'Seuil : 4 absences'),
                    SizedBox(
                      height: 178,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        itemCount: stats.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (context, i) =>
                            _ModuleCard(stat: stats[i]),
                      ),
                    ),
                  ],
                );
              },
            ),
            if (notifs.isNotEmpty) ...[
              SectionTitle(
                'Dernière notification',
                action: 'Tout voir',
                onAction: () => context.go('/etudiant/notifications'),
              ),
              Panel(
                onTap: () => context.go('/etudiant/notifications'),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.majorelleSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.notifications_active_outlined,
                        color: AppColors.majorelle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            notifs.first.titre,
                            style: AppText.body(14.5, weight: FontWeight.w700),
                          ),
                          Text(
                            notifs.first.message,
                            style: AppText.body(12.5, color: AppColors.inkSoft),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      ilYa(notifs.first.date),
                      style: AppText.mono(10.5, color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AssiduiteHero extends StatelessWidget {
  const _AssiduiteHero({
    required this.assiduite,
    required this.absences,
    required this.serie,
    required this.semaine,
  });

  final double assiduite;
  final int absences;
  final int serie;
  final List<JourEtat> semaine;

  @override
  Widget build(BuildContext context) {
    const jours = ['L', 'M', 'M', 'J', 'V', 'S'];
    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AttendanceRing(
                value: assiduite,
                size: 118,
                stroke: 12,
                track: Colors.white.fade(0.15),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      pourcent(assiduite),
                      style: AppText.display(30, color: Colors.white),
                    ),
                    Text(
                      'assiduité',
                      style: AppText.body(11, color: Colors.white60),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$absences absences',
                      style: AppText.display(22, color: Colors.white),
                    ),
                    Text(
                      'ce semestre',
                      style: AppText.body(13, color: Colors.white70),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.saffron,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('🔥', style: TextStyle(fontSize: 13)),
                          const SizedBox(width: 6),
                          Text(
                            'Série : $serie séances',
                            style: AppText.body(
                              12,
                              weight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('CETTE SEMAINE', style: AppText.eyebrow(color: Colors.white60)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < semaine.length; i++)
                _DayDot(label: jours[i], etat: semaine[i]),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.label, required this.etat});

  final String label;
  final JourEtat etat;

  @override
  Widget build(BuildContext context) {
    final (bg, icon, border) = switch (etat) {
      JourEtat.present => (
        AppColors.palmBright,
        Icons.check_rounded,
        Colors.transparent,
      ),
      JourEtat.absent => (
        AppColors.terracotta,
        Icons.close_rounded,
        Colors.transparent,
      ),
      JourEtat.aujourdhui => (Colors.white, Icons.circle, AppColors.saffron),
      JourEtat.aVenir => (
        Colors.white.fade(0.12),
        null,
        Colors.white.fade(0.25),
      ),
      JourEtat.libre => (
        Colors.transparent,
        Icons.remove_rounded,
        Colors.white.fade(0.2),
      ),
    };
    return Column(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            border: Border.all(color: border, width: 2),
          ),
          child: icon == null
              ? null
              : Icon(
                  icon,
                  size: etat == JourEtat.aujourdhui ? 10 : 18,
                  color: etat == JourEtat.aujourdhui
                      ? AppColors.majorelle
                      : (etat == JourEtat.libre
                            ? Colors.white38
                            : AppColors.ink),
                ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: AppText.mono(
            11,
            color: Colors.white70,
            weight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({required this.stat});

  final ModuleStat stat;

  @override
  Widget build(BuildContext context) {
    final color = stat.alerte
        ? AppColors.terracotta
        : (stat.absences == 0 ? AppColors.palm : AppColors.majorelle);
    return SizedBox(
      width: 150,
      child: Panel(
        borderColor: stat.alerte
            ? AppColors.terracotta.fade(0.5)
            : AppColors.line,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AttendanceRing(
              value: stat.assiduite,
              size: 46,
              stroke: 5,
              color: color,
              child: Text(
                '${stat.absences}',
                style: AppText.mono(
                  14,
                  color: AppColors.ink,
                  weight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              stat.module,
              style: AppText.body(14, weight: FontWeight.w700, height: 1.2),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            if (stat.alerte)
              const StatusChip(
                label: 'Seuil proche',
                fg: AppColors.terracotta,
                bg: AppColors.terracottaSoft,
                icon: Icons.warning_amber_rounded,
                dense: true,
              )
            else
              Text(
                '${stat.absences} abs. / ${stat.seances}',
                style: AppText.mono(11.5, color: AppColors.inkSoft),
              ),
          ],
        ),
      ),
    );
  }
}
