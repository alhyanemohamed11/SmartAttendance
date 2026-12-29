import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/mock_data.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/zellige.dart';
import '../application/prof_providers.dart';

class ProfHistoriqueScreen extends ConsumerWidget {
  const ProfHistoriqueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(historiqueProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 130),
          children: [
            const PageTitle(eyebrow: 'Appels validés', title: 'Historique'),
            const SizedBox(height: 20),
            async.when(
              loading: () => const Column(
                children: [
                  SkeletonBox(height: 150, radius: 28),
                  SizedBox(height: 14),
                  SkeletonList(count: 4, height: 76),
                ],
              ),
              error: (e, _) => EmptyState(
                icon: Icons.cloud_off_rounded,
                title: 'Erreur',
                message: '$e',
              ),
              data: (list) {
                final moyenne =
                    list
                        .map((s) => s.taux ?? 0.0)
                        .fold<double>(0, (a, b) => a + b) /
                    (list.isEmpty ? 1 : list.length);
                final visage = list
                    .where((s) => s.mode == AppelMode.visage)
                    .length;
                // Regroupement par jour
                final groupes = <DateTime, List<Seance>>{};
                for (final s in list) {
                  final k = DateTime(s.debut.year, s.debut.month, s.debut.day);
                  groupes.putIfAbsent(k, () => []).add(s);
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    HeroCard(
                      child: Row(
                        children: [
                          AttendanceRing(
                            value: moyenne,
                            size: 96,
                            stroke: 10,
                            track: Colors.white.fade(0.15),
                            child: Text(
                              pourcent(moyenne),
                              style: AppText.display(22, color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Présence moyenne',
                                  style: AppText.body(
                                    13,
                                    color: Colors.white70,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${list.length} appel${list.length > 1 ? 's' : ''} validé${list.length > 1 ? 's' : ''}',
                                  style: AppText.display(
                                    21,
                                    color: Colors.white,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 10),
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
                                        Icons.face_rounded,
                                        size: 14,
                                        color: AppColors.saffron,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          '$visage par reconnaissance faciale',
                                          style: AppText.body(
                                            12,
                                            weight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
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
                    ),
                    for (final entry in groupes.entries) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 22, bottom: 10),
                        child: Text(
                          MockData.memeJour(entry.key, DateTime.now())
                              ? 'AUJOURD\'HUI'
                              : jourLong(entry.key).toUpperCase(),
                          style: AppText.eyebrow(),
                        ),
                      ),
                      for (final s in entry.value)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _HistoryTile(seance: s),
                        ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.seance});

  final Seance seance;

  @override
  Widget build(BuildContext context) {
    final t = seance.taux ?? 0.0;
    final color = t >= 0.9
        ? AppColors.palm
        : (t >= 0.8 ? AppColors.saffronDark : AppColors.terracotta);
    return Panel(
      padding: const EdgeInsets.all(14),
      onTap: () => showToast(
        context,
        '${seance.module} · ${seance.presents}/${seance.effectif} présents',
      ),
      child: Row(
        children: [
          AttendanceRing(
            value: t,
            size: 50,
            stroke: 5,
            color: color,
            child: Text(
              '${(t * 100).round()}',
              style: AppText.mono(
                12,
                color: AppColors.ink,
                weight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  seance.module,
                  style: AppText.body(15, weight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  '${seance.groupe} · ${heure(seance.debut)}',
                  style: AppText.body(12.5, color: AppColors.inkSoft),
                ),
              ],
            ),
          ),
          if (seance.mode != null)
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.sand,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                modeIcon(seance.mode!),
                size: 18,
                color: AppColors.majorelle,
              ),
            ),
        ],
      ),
    );
  }
}
