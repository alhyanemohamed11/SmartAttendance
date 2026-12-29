import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/zellige.dart';
import '../application/admin_providers.dart';

enum _F { tous, aEnroler, enroles }

class EnrolementListScreen extends ConsumerStatefulWidget {
  const EnrolementListScreen({super.key});

  @override
  ConsumerState<EnrolementListScreen> createState() =>
      _EnrolementListScreenState();
}

class _EnrolementListScreenState extends ConsumerState<EnrolementListScreen> {
  _F _f = _F.aEnroler;

  @override
  Widget build(BuildContext context) {
    final source = ref.watch(etudiantsProvider);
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
                onPressed: () => ref.invalidate(etudiantsProvider),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    final tous = source.requireValue;
    final enroles = {
      for (final e in tous)
        if (e.enroleVisage) e.id,
      ...ref.watch(enrolesSessionProvider),
    };
    final nb = tous.where((e) => enroles.contains(e.id)).length;
    final list = tous.where((e) {
      final ok = enroles.contains(e.id);
      return switch (_f) {
        _F.tous => true,
        _F.aEnroler => !ok,
        _F.enroles => ok,
      };
    }).toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 130),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: PageTitle(eyebrow: 'Biométrie', title: 'Enrôlement'),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: HeroCard(
                child: Row(
                  children: [
                    AttendanceRing(
                      value: tous.isEmpty ? 0.0 : nb / tous.length,
                      size: 88,
                      stroke: 9,
                      track: Colors.white.fade(0.15),
                      child: Text(
                        '$nb',
                        style: AppText.display(26, color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tous les groupes',
                            style: AppText.eyebrow(color: AppColors.saffron),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '$nb / ${tous.length} étudiants enrôlés',
                            style: AppText.display(20, color: Colors.white),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            nb == tous.length
                                ? 'Groupe prêt pour l\'appel facial ✓'
                                : '${tous.length - nb} empreinte(s) manquante(s)',
                            style: AppText.body(13, color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            FilterBar(
              children: [
                FilterPill(
                  label: 'À enrôler',
                  count: tous.length - nb,
                  selected: _f == _F.aEnroler,
                  onTap: () => setState(() => _f = _F.aEnroler),
                ),
                FilterPill(
                  label: 'Enrôlés',
                  count: nb,
                  selected: _f == _F.enroles,
                  onTap: () => setState(() => _f = _F.enroles),
                ),
                FilterPill(
                  label: 'Tous',
                  count: tous.length,
                  selected: _f == _F.tous,
                  onTap: () => setState(() => _f = _F.tous),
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
                      icon: Icons.verified_rounded,
                      title: 'Tout est à jour',
                      message: 'Tous les étudiants du groupe sont enrôlés.',
                    )
                  else
                    for (final e in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Panel(
                          padding: const EdgeInsets.all(12),
                          radius: 18,
                          onTap: enroles.contains(e.id)
                              ? null
                              : () => context.push('/admin/enrolement/${e.id}'),
                          child: Row(
                            children: [
                              InitialsAvatar(
                                initiales: e.initiales,
                                index: e.avatarIndex,
                                size: 42,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      e.nomComplet,
                                      style: AppText.body(
                                        15,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      e.matricule,
                                      style: AppText.mono(11.5),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Tooltip(
                                    message: 'Enrôler la voix',
                                    child: TextButton.icon(
                                      icon: Icon(
                                        Icons.mic,
                                        color: e.enroleVoix
                                            ? AppColors.palm
                                            : AppColors.majorelle,
                                      ),
                                      label: const Text('Voix'),
                                      onPressed: () => context.push(
                                        '/admin/enrolement-voix/${e.id}',
                                      ),
                                    ),
                                  ),
                                  Text(
                                    e.enroleVoix ? 'Enrôlée' : 'À enrôler',
                                    style: AppText.body(
                                      11,
                                      color: e.enroleVoix
                                          ? AppColors.palm
                                          : AppColors.inkSoft,
                                    ),
                                  ),
                                ],
                              ),
                              if (enroles.contains(e.id))
                                const StatusChip(
                                  label: 'Enrôlé',
                                  fg: AppColors.palm,
                                  bg: AppColors.palmSoft,
                                  icon: Icons.check_circle_rounded,
                                  dense: true,
                                )
                              else
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.majorelle,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.face_retouching_natural_rounded,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Enrôler',
                                        style: AppText.body(
                                          13,
                                          weight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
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
