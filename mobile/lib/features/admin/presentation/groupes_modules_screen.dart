import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../application/admin_providers.dart'
    show dashboardProvider, journalProvider;
import '../application/gestion_providers.dart';
import '../data/gestion_repository.dart';
import 'gestion_widgets.dart';

/// Référentiel pédagogique : groupes (et filières), modules, affectations.
///
/// Les listes viennent de `GestionRepository` ; chaque onglet propose le
/// formulaire d'ajout correspondant.
class GroupesModulesScreen extends ConsumerStatefulWidget {
  const GroupesModulesScreen({super.key});

  @override
  ConsumerState<GroupesModulesScreen> createState() =>
      _GroupesModulesScreenState();
}

class _GroupesModulesScreenState extends ConsumerState<GroupesModulesScreen> {
  int _tab = 0;
  bool _busy = false;

  Widget _poubelle(
    String titre,
    String detail,
    Future<void> Function(GestionRepository) supprimer,
  ) {
    return IconButton(
      tooltip: titre,
      color: AppColors.terracotta,
      icon: const Icon(Icons.delete_outline_rounded),
      onPressed: _busy
          ? null
          : () async {
              final ok = await confirmerAction(
                context,
                titre: '$titre ?',
                message: detail,
                confirmer: 'Supprimer',
              );
              if (!mounted || !ok || _busy) return;
              setState(() => _busy = true);
              try {
                await supprimer(ref.read(gestionRepositoryProvider));
                if (!mounted) return;
                ref.invalidate(dashboardProvider);
                ref.invalidate(journalProvider);
                await _rafraichir();
                if (mounted) showToast(context, 'Suppression effectuée');
              } catch (e) {
                if (mounted)
                  showToast(
                    context,
                    e is GestionException
                        ? e.message
                        : 'Suppression impossible.',
                    icon: Icons.error_outline_rounded,
                  );
              } finally {
                if (mounted) setState(() => _busy = false);
              }
            },
    );
  }

  Future<void> _rafraichir() async {
    ref.invalidate(filieresProvider);
    ref.invalidate(groupesProvider);
    ref.invalidate(modulesProvider);
    ref.invalidate(affectationsProvider);
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppTopBar(
              title: 'Groupes & modules',
              subtitle: 'Filières, groupes, modules et affectations',
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.paper,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    for (final (i, label) in const [
                      (0, 'Groupes'),
                      (1, 'Modules'),
                      (2, 'Affectations'),
                    ])
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _tab = i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _tab == i
                                  ? AppColors.ink
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              label,
                              style: AppText.body(
                                13,
                                weight: FontWeight.w700,
                                color: _tab == i
                                    ? AppColors.paper
                                    : AppColors.inkSoft,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _rafraichir,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: switch (_tab) {
                    0 => _groupes(),
                    1 => _modules(),
                    _ => _affectations(),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _groupes() {
    final groupes = ref.watch(groupesProvider);
    final filieres = ref.watch(filieresProvider);
    return ListView(
      key: const ValueKey('g'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: SecondaryButton(
                label: 'Groupe',
                icon: Icons.add_rounded,
                onPressed: () => context.push('/admin/groupes/nouveau'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SecondaryButton(
                label: 'Filière',
                icon: Icons.add_rounded,
                onPressed: () => context.push('/admin/filieres/nouvelle'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AsyncValueView<List<Filiere>>(
          value: filieres,
          onRetry: () => ref.invalidate(filieresProvider),
          builder: (liste) => liste.isEmpty
              ? const SizedBox.shrink()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('FILIÈRES', style: AppText.eyebrow()),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final f in liste)
                          StatusChip(
                            label: '${f.code} · ${f.libelle}',
                            fg: AppColors.majorelle,
                            bg: AppColors.majorelleSoft,
                            dense: true,
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                  ],
                ),
        ),
        AsyncValueView<List<Groupe>>(
          value: groupes,
          onRetry: () => ref.invalidate(groupesProvider),
          builder: (liste) => liste.isEmpty
              ? const EmptyState(
                  icon: Icons.groups_rounded,
                  title: 'Aucun groupe',
                  message: 'Ajoutez un groupe pour y inscrire des étudiants.',
                )
              : Column(
                  children: [
                    for (final g in liste)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Panel(
                          child: Row(
                            children: [
                              Container(
                                width: 54,
                                height: 54,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppColors.majorelleSoft,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Text(
                                  '${g.effectif}',
                                  style: AppText.mono(
                                    16,
                                    color: AppColors.majorelle,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(g.libelle, style: AppText.display(18)),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${g.filiere} · ${g.effectif} étudiants${g.anneeUniversitaire.isEmpty ? '' : ' · ${g.anneeUniversitaire}'}',
                                      style: AppText.body(
                                        13,
                                        color: AppColors.inkSoft,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _poubelle(
                                'Supprimer le groupe',
                                '${g.code} · ${g.libelle}',
                                (r) => r.supprimerGroupe(g.id),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _modules() {
    final modules = ref.watch(modulesProvider);
    return ListView(
      key: const ValueKey('m'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        SecondaryButton(
          label: 'Nouveau module',
          icon: Icons.add_rounded,
          onPressed: () => context.push('/admin/modules/nouveau'),
        ),
        const SizedBox(height: 16),
        AsyncValueView<List<ModuleInfo>>(
          value: modules,
          onRetry: () => ref.invalidate(modulesProvider),
          builder: (liste) => liste.isEmpty
              ? const EmptyState(
                  icon: Icons.menu_book_outlined,
                  title: 'Aucun module',
                  message: 'Ajoutez un module pour planifier des séances.',
                )
              : Column(
                  children: [
                    for (final m in liste)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Panel(
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.ink,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  m.code,
                                  style: AppText.mono(
                                    12,
                                    color: AppColors.saffron,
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
                                      m.libelle,
                                      style: AppText.body(
                                        15,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${m.filiere} · ${m.heures} h',
                                      style: AppText.body(
                                        12.5,
                                        color: AppColors.inkSoft,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _poubelle(
                                'Supprimer le module',
                                '${m.code} · ${m.libelle}',
                                (r) => r.supprimerModule(m.id),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _affectations() {
    final affectations = ref.watch(affectationsProvider);
    return ListView(
      key: const ValueKey('a'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        SecondaryButton(
          label: 'Nouvelle affectation',
          icon: Icons.add_rounded,
          onPressed: () => context.push('/admin/affectations/nouvelle'),
        ),
        const SizedBox(height: 16),
        AsyncValueView<List<Affectation>>(
          value: affectations,
          onRetry: () => ref.invalidate(affectationsProvider),
          builder: (liste) => liste.isEmpty
              ? const EmptyState(
                  icon: Icons.assignment_ind_outlined,
                  title: 'Aucune affectation',
                  message: 'Affectez un professeur à un module et à un groupe.',
                )
              : Column(
                  children: [
                    for (final a in liste)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Panel(
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      a.prof,
                                      style: AppText.body(
                                        15,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: StatusChip(
                                            label: a.module,
                                            fg: AppColors.majorelle,
                                            bg: AppColors.majorelleSoft,
                                            dense: true,
                                          ),
                                        ),
                                        const Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                          child: Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 14,
                                            color: AppColors.inkMuted,
                                          ),
                                        ),
                                        StatusChip(
                                          label: a.groupe,
                                          fg: AppColors.saffronDark,
                                          bg: AppColors.saffronSoft,
                                          dense: true,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _poubelle(
                                'Supprimer l’affectation',
                                '${a.prof} · ${a.module} · ${a.groupe}',
                                (r) => r.supprimerAffectation(a.id),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
