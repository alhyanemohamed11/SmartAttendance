import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/zellige.dart';
import '../application/etudiant_providers.dart';

class AbsenceDetailScreen extends ConsumerWidget {
  const AbsenceDetailScreen({super.key, required this.absenceId});

  final String absenceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(mesAbsencesProvider);
    if (asyncData.isLoading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (asyncData.hasError)
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => ref.invalidate(mesAbsencesProvider),
            child: const Text('Erreur de chargement — Réessayer'),
          ),
        ),
      );
    final list = asyncData.requireValue;
    final matches = list.where((x) => x.id == absenceId);
    if (matches.isEmpty)
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Absence introuvable')),
      );
    final a = matches.first;

    final etapes = <(String, String, bool)>[
      (
        'Absence enregistrée',
        '${dateCourte(a.debut)} · ${heure(a.fin)} · validée par ${a.prof}',
        true,
      ),
      ('Notification envoyée', 'Push FCM sur votre téléphone', true),
      if (a.statut == AbsenceStatut.enReclamation) ...[
        ('Réclamation envoyée', 'Motif et justificatif transmis', true),
        ('En cours de traitement', 'Réponse sous 48 h ouvrées', false),
      ],
      if (a.statut == AbsenceStatut.justifiee)
        (
          'Absence justifiée',
          'Réclamation acceptée par l\'administration',
          true,
        ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Détail de l\'absence',
              trailing: StatusChip.absence(a.statut),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  HeroCard(
                    child: Row(
                      children: [
                        Container(
                          width: 74,
                          height: 82,
                          decoration: BoxDecoration(
                            color: AppColors.paper,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                jourCourt(a.debut).toUpperCase(),
                                style: AppText.mono(
                                  11,
                                  color: AppColors.terracotta,
                                  weight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${a.debut.day}',
                                style: AppText.display(32),
                              ),
                              Text(moisCourt(a.debut), style: AppText.mono(11)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.module,
                                style: AppText.display(24, color: Colors.white),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${heure(a.debut)} – ${heure(a.fin)}',
                                style: AppText.mono(
                                  13,
                                  color: Colors.white.fade(0.85),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Panel(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: Column(
                      children: [
                        InfoRow(
                          icon: Icons.person_outline_rounded,
                          label: 'Professeur',
                          value: a.prof,
                        ),
                        const Divider(height: 1),
                        InfoRow(
                          icon: Icons.meeting_room_outlined,
                          label: 'Salle',
                          value: a.salle,
                        ),
                        const Divider(height: 1),
                        InfoRow(
                          icon: modeIcon(a.mode),
                          label: 'Mode d\'appel',
                          value: a.mode == AppelMode.visage
                              ? 'Reconnaissance faciale'
                              : 'Appel manuel',
                        ),
                      ],
                    ),
                  ),
                  if (a.mode == AppelMode.visage) ...[
                    const SizedBox(height: 12),
                    const InfoBanner(
                      icon: Icons.info_outline_rounded,
                      text: 'Proposée par l\'IA puis confirmée par votre professeur. Si vous étiez présent(e), signalez une erreur de reconnaissance.',
                    ),
                  ],
                  const SectionTitle('Suivi'),
                  for (var i = 0; i < etapes.length; i++)
                    _TimelineItem(
                      titre: etapes[i].$1,
                      detail: etapes[i].$2,
                      fait: etapes[i].$3,
                      dernier: i == etapes.length - 1,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: a.statut == AbsenceStatut.nonJustifiee
          ? BottomActionBar(
              child: PrimaryButton(
                label: 'Faire une réclamation',
                icon: Icons.edit_note_rounded,
                onPressed: () =>
                    context.push('/etudiant/absences/${a.id}/reclamation'),
              ),
            )
          : null,
    );
  }
}

class _TimelineItem extends StatelessWidget {
  const _TimelineItem({
    required this.titre,
    required this.detail,
    required this.fait,
    required this.dernier,
  });

  final String titre;
  final String detail;
  final bool fait;
  final bool dernier;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 26,
            child: Column(
              children: [
                Container(
                  width: 18,
                  height: 18,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    color: fait ? AppColors.majorelle : AppColors.paper,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: fait ? AppColors.majorelle : AppColors.saffron,
                      width: 3,
                    ),
                  ),
                ),
                if (!dernier)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: AppColors.line,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titre, style: AppText.body(15, weight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: AppText.body(13, color: AppColors.inkSoft),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
