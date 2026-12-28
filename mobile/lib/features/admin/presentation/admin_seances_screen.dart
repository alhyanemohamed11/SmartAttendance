import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';
import '../application/admin_providers.dart'
    show dashboardProvider, journalProvider;
import '../application/gestion_providers.dart';
import '../data/gestion_repository.dart';
import 'gestion_widgets.dart';

enum _Filtre { toutes, aVenir, aValider, validees }

/// Vue administrateur des séances : consultation, création, suppression.
class AdminSeancesScreen extends ConsumerStatefulWidget {
  const AdminSeancesScreen({super.key});

  @override
  ConsumerState<AdminSeancesScreen> createState() => _AdminSeancesScreenState();
}

class _AdminSeancesScreenState extends ConsumerState<AdminSeancesScreen> {
  _Filtre _filtre = _Filtre.aVenir;

  static bool _aVenir(Seance s, DateTime now) =>
      !s.validee && s.debut.isAfter(now);
  static bool _aValider(Seance s, DateTime now) =>
      !s.validee && !s.debut.isAfter(now);

  Future<void> _rafraichir() async {
    ref.invalidate(seancesAdminProvider);
    await ref.read(seancesAdminProvider.future).catchError((_) => <Seance>[]);
  }

  Future<void> _supprimer(Seance s) async {
    final ok = await confirmerAction(
      context,
      titre: s.validee
          ? 'Supprimer cet appel validé ?'
          : 'Supprimer la séance ?',
      message:
          '${s.module} · ${s.groupe}\n${jourLong(s.debut)} à ${heure(s.debut)}'
          "${s.validee ? '\n\nLa séance, les absences et les notifications associées seront définitivement supprimées. Une réclamation liée bloque la suppression.' : ''}",
      confirmer: s.validee ? 'Supprimer définitivement' : 'Supprimer',
    );
    if (!ok || !mounted) return;
    try {
      await ref
          .read(gestionRepositoryProvider)
          .supprimerSeance(s.id, confirmerValidee: s.validee);
      if (!mounted) return;
      ref.invalidate(dashboardProvider);
      ref.invalidate(journalProvider);
      ref.invalidate(seancesAdminProvider);
      if (mounted) showToast(context, 'Séance supprimée');
    } on GestionException catch (e) {
      if (mounted)
        showToast(context, e.message, icon: Icons.error_outline_rounded);
    } catch (_) {
      if (mounted)
        showToast(
          context,
          'Suppression impossible. Réessayez.',
          icon: Icons.error_outline_rounded,
        );
    }
  }

  void _details(Seance s) {
    showAppSheet<void>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.module, style: AppText.display(22)),
          const SizedBox(height: 4),
          Text(
            '${jourLong(s.debut)} · ${heure(s.debut)} – ${heure(s.fin)}',
            style: AppText.body(14, color: AppColors.inkSoft),
          ),
          const SizedBox(height: 12),
          InfoRow(icon: Icons.groups_rounded, label: 'Groupe', value: s.groupe),
          InfoRow(
            icon: Icons.person_outline_rounded,
            label: 'Professeur',
            value: s.professeur.isEmpty ? '—' : s.professeur,
          ),
          InfoRow(
            icon: Icons.meeting_room_outlined,
            label: 'Salle',
            value: s.salle,
          ),
          InfoRow(
            icon: Icons.people_alt_outlined,
            label: 'Effectif',
            value: '${s.effectif}',
          ),
          if (s.validee)
            InfoRow(
              icon: Icons.how_to_reg_rounded,
              label: 'Présents',
              value: '${s.presents ?? '—'}',
            ),
          const SizedBox(height: 14),
          SecondaryButton(
            label: s.validee
                ? 'Supprimer la séance validée'
                : 'Supprimer la séance',
            icon: Icons.delete_outline_rounded,
            color: AppColors.terracotta,
            onPressed: () {
              Navigator.of(ctx).pop();
              _supprimer(s);
            },
          ),
        ],
      ),
    );
  }

  Widget _liste(List<Seance> toutes) {
    final now = DateTime.now();
    final nbAVenir = toutes.where((s) => _aVenir(s, now)).length;
    final nbAValider = toutes.where((s) => _aValider(s, now)).length;
    final nbValidees = toutes.where((s) => s.validee).length;

    final filtrees =
        toutes.where((s) {
          switch (_filtre) {
            case _Filtre.toutes:
              return true;
            case _Filtre.aVenir:
              return _aVenir(s, now);
            case _Filtre.aValider:
              return _aValider(s, now);
            case _Filtre.validees:
              return s.validee;
          }
        }).toList()..sort(
          (a, b) => _filtre == _Filtre.aVenir
              ? a.debut.compareTo(b.debut)
              : b.debut.compareTo(a.debut),
        );

    final pills = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          FilterPill(
            label: 'À venir',
            count: nbAVenir,
            selected: _filtre == _Filtre.aVenir,
            onTap: () => setState(() => _filtre = _Filtre.aVenir),
          ),
          const SizedBox(width: 8),
          FilterPill(
            label: 'À valider',
            count: nbAValider,
            selected: _filtre == _Filtre.aValider,
            onTap: () => setState(() => _filtre = _Filtre.aValider),
          ),
          const SizedBox(width: 8),
          FilterPill(
            label: 'Validées',
            count: nbValidees,
            selected: _filtre == _Filtre.validees,
            onTap: () => setState(() => _filtre = _Filtre.validees),
          ),
          const SizedBox(width: 8),
          FilterPill(
            label: 'Toutes',
            count: toutes.length,
            selected: _filtre == _Filtre.toutes,
            onTap: () => setState(() => _filtre = _Filtre.toutes),
          ),
        ],
      ),
    );

    if (filtrees.isEmpty) {
      return Column(
        children: [
          pills,
          const EmptyState(
            icon: Icons.event_busy_rounded,
            title: 'Aucune séance',
            message: 'Aucune séance ne correspond à ce filtre.',
          ),
        ],
      );
    }

    final enfants = <Widget>[pills];
    DateTime? jourCourant;
    for (final s in filtrees) {
      final jour = DateTime(s.debut.year, s.debut.month, s.debut.day);
      if (jourCourant != jour) {
        jourCourant = jour;
        enfants.add(SectionTitle(jourLong(jour)));
      }
      enfants.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _SeanceTile(seance: s, now: now, onTap: () => _details(s)),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: enfants,
    );
  }

  @override
  Widget build(BuildContext context) {
    final seances = ref.watch(seancesAdminProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Séances',
              subtitle: 'Planification et suivi',
              trailing: RoundIconButton(
                icon: Icons.add_rounded,
                background: AppColors.ink,
                foreground: AppColors.paper,
                borderColor: AppColors.ink,
                onTap: () => context.push('/admin/seances/nouvelle'),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _rafraichir,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    AsyncValueView<List<Seance>>(
                      value: seances,
                      onRetry: () => ref.invalidate(seancesAdminProvider),
                      builder: _liste,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SeanceTile extends StatelessWidget {
  const _SeanceTile({
    required this.seance,
    required this.now,
    required this.onTap,
  });

  final Seance seance;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = seance;
    final chip = s.validee
        ? const StatusChip(
            label: 'Validée',
            fg: AppColors.palm,
            bg: AppColors.palmSoft,
            icon: Icons.verified_rounded,
            dense: true,
          )
        : s.debut.isAfter(now)
        ? const StatusChip(
            label: 'À venir',
            fg: AppColors.majorelle,
            bg: AppColors.majorelleSoft,
            icon: Icons.event_rounded,
            dense: true,
          )
        : const StatusChip(
            label: 'À valider',
            fg: AppColors.saffronDark,
            bg: AppColors.saffronSoft,
            icon: Icons.hourglass_top_rounded,
            dense: true,
          );

    return Panel(
      onTap: onTap,
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                heure(s.debut),
                style: AppText.mono(
                  15,
                  color: AppColors.ink,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                heure(s.fin),
                style: AppText.mono(12, color: AppColors.inkMuted),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Container(width: 1, height: 42, color: AppColors.line),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.module,
                  style: AppText.body(15, weight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  '${s.groupe} · ${s.salle}${s.professeur.isEmpty ? '' : ' · ${s.professeur}'}',
                  style: AppText.body(12.5, color: AppColors.inkSoft),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          chip,
        ],
      ),
    );
  }
}
