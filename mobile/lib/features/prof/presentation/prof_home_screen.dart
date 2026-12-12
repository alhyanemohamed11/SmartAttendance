import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/session_ticket.dart';
import '../../../core/widgets/zellige.dart';
import '../../auth/application/auth_controller.dart';
import '../application/prof_providers.dart';
import 'prof_actions.dart';

class ProfHomeScreen extends ConsumerWidget {
  const ProfHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    final seancesAsync = ref.watch(seancesDuJourProvider);
    final validations = ref.watch(validationsProvider);
    final now = DateTime.now();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.majorelle,
          onRefresh: () => ref.refresh(seancesDuJourProvider.future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 130),
            children: [
              PageTitle(
                eyebrow: jourLong(now),
                title: 'Bonjour,\nPr. ${user?.nom ?? ''}',
                trailing: RoundIconButton(
                  icon: Icons.notifications_none_rounded,
                  badge: true,
                  onTap: () => showToast(
                    context,
                    '2 réclamations en attente sur vos séances.',
                    icon: Icons.mark_email_unread_rounded,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              seancesAsync.when(
                loading: () => const Column(
                  children: [
                    SkeletonBox(height: 210, radius: 28),
                    SizedBox(height: 14),
                    SkeletonList(count: 3),
                  ],
                ),
                error: (e, _) => EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Connexion impossible',
                  message: 'Tirez vers le bas pour réessayer.\n$e',
                ),
                data: (raw) {
                  final seances = [
                    for (final s in raw) avecValidation(s, validations),
                  ];
                  final prochaine = seances
                      .where((s) => !s.validee)
                      .cast<Seance?>()
                      .firstWhere((_) => true, orElse: () => null);
                  final faites = seances.where((s) => s.validee).toList();
                  final taux = faites.isEmpty
                      ? 0.0
                      : faites
                                .map((s) => s.taux ?? 0.0)
                                .reduce((a, b) => a + b) /
                            faites.length;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (prochaine != null)
                        _NextSessionHero(
                          seance: prochaine,
                          onStart: () => ouvrirSeance(context, ref, prochaine),
                        )
                      else
                        const _AllDoneHero(),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: StatTile(
                              value: '${faites.length}/${seances.length}',
                              label: 'Appels faits',
                              icon: Icons.task_alt_rounded,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: StatTile(
                              value: faites.isEmpty ? '—' : pourcent(taux),
                              label: 'Présence moyenne',
                              icon: Icons.trending_up_rounded,
                              accent: AppColors.palm,
                              accentSoft: AppColors.palmSoft,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: StatTile(
                              value: '2',
                              label: 'Réclamations',
                              icon: Icons.mark_email_unread_outlined,
                              accent: AppColors.saffronDark,
                              accentSoft: AppColors.saffronSoft,
                            ),
                          ),
                        ],
                      ),
                      const SectionTitle('Aujourd\'hui'),
                      for (final s in seances)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SessionTicket(
                            seance: s,
                            highlight: identical(s, prochaine),
                            onTap: () => ouvrirSeance(context, ref, s),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NextSessionHero extends StatelessWidget {
  const _NextSessionHero({required this.seance, required this.onStart});

  final Seance seance;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final s = seance;
    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'PROCHAINE SÉANCE',
                style: AppText.eyebrow(color: AppColors.saffron),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.fade(0.14),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      compteARebours(s.debut, s.fin),
                      style: AppText.body(
                        12,
                        weight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(s.module, style: AppText.display(30, color: Colors.white)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _HeroMeta(icon: Icons.groups_rounded, text: s.groupe),
              _HeroMeta(icon: Icons.meeting_room_outlined, text: s.salle),
              _HeroMeta(
                icon: Icons.access_time_rounded,
                text: '${heure(s.debut)} – ${heure(s.fin)}',
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton(
              onPressed: onStart,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.saffron,
                foregroundColor: AppColors.ink,
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Lancer l\'appel'),
                  SizedBox(width: 10),
                  Icon(Icons.arrow_forward_rounded, size: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroMeta extends StatelessWidget {
  const _HeroMeta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: Colors.white70),
        const SizedBox(width: 5),
        Text(
          text,
          style: AppText.body(
            13.5,
            color: Colors.white.fade(0.85),
            weight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _AllDoneHero extends StatelessWidget {
  const _AllDoneHero();

  @override
  Widget build(BuildContext context) {
    return HeroCard(
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.saffron,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.done_all_rounded,
              color: AppColors.ink,
              size: 30,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Journée bouclée',
                  style: AppText.display(24, color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tous vos appels du jour sont validés.',
                  style: AppText.body(14, color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
