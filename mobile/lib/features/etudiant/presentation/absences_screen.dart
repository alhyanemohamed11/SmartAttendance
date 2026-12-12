import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';
import '../application/etudiant_providers.dart';

class AbsencesScreen extends ConsumerStatefulWidget {
  const AbsencesScreen({super.key});

  @override
  ConsumerState<AbsencesScreen> createState() => _AbsencesScreenState();
}

class _AbsencesScreenState extends ConsumerState<AbsencesScreen> {
  AbsenceStatut? _filtre;

  @override
  Widget build(BuildContext context) {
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
    final all = asyncData.requireValue;
    final list = _filtre == null
        ? all
        : all.where((a) => a.statut == _filtre).toList();
    int n(AbsenceStatut s) => all.where((a) => a.statut == s).length;

    final groupes = <String, List<Absence>>{};
    for (final a in list) {
      groupes.putIfAbsent(moisAnnee(a.debut), () => []).add(a);
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 130),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: PageTitle(
                eyebrow: '${all.length} au total',
                title: 'Mes absences',
              ),
            ),
            const SizedBox(height: 18),
            FilterBar(
              children: [
                FilterPill(
                  label: 'Toutes',
                  count: all.length,
                  selected: _filtre == null,
                  onTap: () => setState(() => _filtre = null),
                ),
                FilterPill(
                  label: 'Non justifiées',
                  count: n(AbsenceStatut.nonJustifiee),
                  selected: _filtre == AbsenceStatut.nonJustifiee,
                  onTap: () =>
                      setState(() => _filtre = AbsenceStatut.nonJustifiee),
                ),
                FilterPill(
                  label: 'En réclamation',
                  count: n(AbsenceStatut.enReclamation),
                  selected: _filtre == AbsenceStatut.enReclamation,
                  onTap: () =>
                      setState(() => _filtre = AbsenceStatut.enReclamation),
                ),
                FilterPill(
                  label: 'Justifiées',
                  count: n(AbsenceStatut.justifiee),
                  selected: _filtre == AbsenceStatut.justifiee,
                  onTap: () =>
                      setState(() => _filtre = AbsenceStatut.justifiee),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (list.isEmpty)
                    const EmptyState(
                      icon: Icons.celebration_outlined,
                      title: 'Rien à signaler',
                      message: 'Aucune absence dans cette catégorie 🎉',
                    )
                  else
                    for (final entry in groupes.entries) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 22, bottom: 10),
                        child: Text(entry.key, style: AppText.eyebrow()),
                      ),
                      for (final a in entry.value)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: AbsenceTile(
                            absence: a,
                            onTap: () =>
                                context.push('/etudiant/absences/${a.id}'),
                          ),
                        ),
                    ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AbsenceTile extends StatelessWidget {
  const AbsenceTile({super.key, required this.absence, this.onTap});

  final Absence absence;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final a = absence;
    return Panel(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 56,
            height: 60,
            decoration: BoxDecoration(
              color: AppColors.sand,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${a.debut.day}', style: AppText.display(22)),
                Text(
                  moisCourt(a.debut),
                  style: AppText.mono(10.5, color: AppColors.inkSoft),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.module,
                  style: AppText.body(15, weight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(modeIcon(a.mode), size: 13, color: AppColors.inkMuted),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '${heure(a.debut)} – ${heure(a.fin)} · ${a.salle}',
                        style: AppText.body(12.5, color: AppColors.inkSoft),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                StatusChip.absence(a.statut),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
        ],
      ),
    );
  }
}
