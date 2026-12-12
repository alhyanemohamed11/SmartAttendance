import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';
import '../application/admin_providers.dart';

class AdminReclamationsScreen extends ConsumerStatefulWidget {
  const AdminReclamationsScreen({super.key});

  @override
  ConsumerState<AdminReclamationsScreen> createState() =>
      _AdminReclamationsScreenState();
}

class _AdminReclamationsScreenState
    extends ConsumerState<AdminReclamationsScreen> {
  ReclamationStatut? _filtre = ReclamationStatut.enAttente;

  @override
  Widget build(BuildContext context) {
    final source = ref.watch(reclamationsListeProvider);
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
                onPressed: () => ref.invalidate(reclamationsListeProvider),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    final all = source.requireValue;
    final list = _filtre == null
        ? all
        : all.where((r) => r.statut == _filtre).toList();
    int n(ReclamationStatut s) => all.where((r) => r.statut == s).length;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 130),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: PageTitle(
                eyebrow: 'Justifications',
                title: 'Réclamations',
              ),
            ),
            const SizedBox(height: 18),
            FilterBar(
              children: [
                FilterPill(
                  label: 'En attente',
                  count: n(ReclamationStatut.enAttente),
                  selected: _filtre == ReclamationStatut.enAttente,
                  onTap: () =>
                      setState(() => _filtre = ReclamationStatut.enAttente),
                ),
                FilterPill(
                  label: 'Acceptées',
                  count: n(ReclamationStatut.acceptee),
                  selected: _filtre == ReclamationStatut.acceptee,
                  onTap: () =>
                      setState(() => _filtre = ReclamationStatut.acceptee),
                ),
                FilterPill(
                  label: 'Refusées',
                  count: n(ReclamationStatut.refusee),
                  selected: _filtre == ReclamationStatut.refusee,
                  onTap: () =>
                      setState(() => _filtre = ReclamationStatut.refusee),
                ),
                FilterPill(
                  label: 'Toutes',
                  count: all.length,
                  selected: _filtre == null,
                  onTap: () => setState(() => _filtre = null),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  if (list.isEmpty)
                    const EmptyState(
                      icon: Icons.inbox_rounded,
                      title: 'Boîte vide',
                      message: 'Aucune réclamation dans cette catégorie.',
                    )
                  else
                    for (final r in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ReclamationCard(
                          reclamation: r,
                          onTap: () =>
                              context.push('/admin/reclamations/${r.id}'),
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

class ReclamationCard extends StatelessWidget {
  const ReclamationCard({super.key, required this.reclamation, this.onTap});

  final Reclamation reclamation;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final r = reclamation;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InitialsAvatar(
                initiales: r.etudiant.initiales,
                index: r.etudiant.avatarIndex,
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.etudiant.nomComplet,
                      style: AppText.body(15, weight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      ilYa(r.creeLe),
                      style: AppText.mono(11, color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              StatusChip.reclamation(r.statut),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.sand,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(modeIcon(r.mode), size: 15, color: AppColors.inkSoft),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${r.module} · ${dateCourte(r.dateAbsence)} ${heure(r.dateAbsence)}',
                        style: AppText.body(13, weight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '« ${r.description} »',
                  style: AppText.body(
                    13,
                    color: AppColors.inkSoft,
                    height: 1.35,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              StatusChip(
                label: r.motif,
                fg: AppColors.majorelle,
                bg: AppColors.majorelleSoft,
                dense: true,
              ),
              if (r.justificatif != null) ...[
                const StatusChip(
                  label: 'Justificatif',
                  fg: AppColors.inkSoft,
                  bg: AppColors.slateSoft,
                  icon: Icons.attach_file_rounded,
                  dense: true,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
