import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/mock_data.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/session_ticket.dart';
import '../application/prof_providers.dart';
import 'prof_actions.dart';

class ProfSeancesScreen extends ConsumerStatefulWidget {
  const ProfSeancesScreen({super.key});

  @override
  ConsumerState<ProfSeancesScreen> createState() => _ProfSeancesScreenState();
}

class _ProfSeancesScreenState extends ConsumerState<ProfSeancesScreen> {
  late DateTime _jour;
  late final List<DateTime> _semaine;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final lundi = today.subtract(Duration(days: today.weekday - 1));
    _semaine = List.generate(6, (i) => lundi.add(Duration(days: i)));
    _jour = today.weekday == DateTime.sunday ? lundi : today;
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(seancesParDateProvider(_jour));
    final validations = ref.watch(validationsProvider);
    final seances = [
      for (final s in async.valueOrNull ?? []) avecValidation(s, validations),
    ];
    final now = DateTime.now();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 130),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: PageTitle(
                eyebrow: 'Emploi du temps',
                title: 'Mes séances',
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 82,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: _semaine.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final d = _semaine[i];
                  final selected = MockData.memeJour(d, _jour);
                  final isToday = MockData.memeJour(d, now);
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _jour = d);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 58,
                      decoration: BoxDecoration(
                        color: selected ? AppColors.majorelle : AppColors.paper,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected
                              ? AppColors.majorelle
                              : AppColors.line,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            jourCourt(d),
                            style: AppText.body(
                              12,
                              weight: FontWeight.w700,
                              color: selected
                                  ? Colors.white70
                                  : AppColors.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${d.day}',
                            style: AppText.display(
                              22,
                              color: selected ? Colors.white : AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isToday
                                  ? AppColors.saffron
                                  : Colors.transparent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionTitle(
                    MockData.memeJour(_jour, now)
                        ? 'Aujourd\'hui'
                        : jourLong(_jour),
                    action:
                        '${seances.length} séance${seances.length > 1 ? 's' : ''}',
                  ),
                  if (async.isLoading)
                    const SkeletonList(count: 3)
                  else if (async.hasError)
                    TextButton(
                      onPressed: () =>
                          ref.invalidate(seancesParDateProvider(_jour)),
                      child: Text('${async.error} — Réessayer'),
                    )
                  else if (seances.isEmpty)
                    const EmptyState(
                      icon: Icons.free_breakfast_outlined,
                      title: 'Aucune séance',
                      message: 'Profitez-en pour préparer vos cours ☕',
                    )
                  else
                    for (final s in seances)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: SessionTicket(
                          seance: s,
                          onTap: () => ouvrirSeance(context, ref, s),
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
