import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../../admin/application/admin_providers.dart';
import '../application/appel_controller.dart';
import '../application/prof_providers.dart';
import 'manual_call_screen.dart';

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({super.key, required this.seanceId});

  final String seanceId;

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  /// null = tous les statuts.
  PresenceStatus? _filtre;
  bool _busy = false;

  Future<void> _valider() async {
    if (_busy) return;
    final st = ref.read(appelControllerProvider);
    final ok = await showAppSheet<bool>(
      context,
      (ctx) =>
          ConfirmValidationSheet(presents: st.presents, absents: st.absents),
    );
    if (ok != true || !mounted) return;
    if (!AppConfig.useMock) {
      // Mode réel : l'appel vérifié par le professeur est enregistré par
      // `POST /api/absences/valider` (mode visage).
      setState(() => _busy = true);
      try {
        final notifier = ref.read(appelControllerProvider.notifier);
        notifier.choisirMode(AppelMode.visage);
        await notifier.validerAppel();
        if (mounted) context.go('/prof/appel/${widget.seanceId}/confirmation');
      } on ApiException catch (e) {
        if (mounted) showToast(context, e.message, icon: Icons.error_outline_rounded);
      } catch (e) {
        if (mounted) showToast(context, '$e', icon: Icons.error_outline_rounded);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    final s = st.seance;
    ref.read(appelControllerProvider.notifier).finaliser();
    if (s != null) {
      ref
          .read(validationsProvider.notifier)
          .valider(s.id, st.presents, AppelMode.visage);
    }
    context.go('/prof/appel/${widget.seanceId}/confirmation');
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(appelControllerProvider);
    final enrolesSession = ref.watch(enrolesSessionProvider);
    final seuils =
        ref.watch(parametresProvider).asData?.value ?? const Parametres();
    final notifier = ref.read(appelControllerProvider.notifier);

    // Ordre : à vérifier d'abord, puis non reconnus, présents, absents.
    const ordre = [
      PresenceStatus.aVerifier,
      PresenceStatus.nonReconnu,
      PresenceStatus.present,
      PresenceStatus.absent,
    ];
    final matches = [...st.matches]
      ..sort((a, b) {
        final sa = st.statuts[a.etudiant.id] ?? a.statut;
        final sb = st.statuts[b.etudiant.id] ?? b.statut;
        return ordre.indexOf(sa).compareTo(ordre.indexOf(sb));
      });
    final visibles = _filtre == null
        ? matches
        : matches.where((m) => st.statuts[m.etudiant.id] == _filtre).toList();
    final aVerifier = st.aVerifier;
    final nonReconnus = st.compter(PresenceStatus.nonReconnu);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Résultats',
              subtitle: st.seance == null
                  ? null
                  : '${st.seance!.module} · ${st.seance!.groupe}',
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryCard(
                          count: st.presents,
                          label: 'Présents\nproposés',
                          status: PresenceStatus.present,
                          selected: _filtre == PresenceStatus.present,
                          onTap: () => setState(
                            () => _filtre = _filtre == PresenceStatus.present
                                ? null
                                : PresenceStatus.present,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SummaryCard(
                          count: aVerifier,
                          label: 'À\nvérifier',
                          status: PresenceStatus.aVerifier,
                          selected: _filtre == PresenceStatus.aVerifier,
                          onTap: () => setState(
                            () => _filtre = _filtre == PresenceStatus.aVerifier
                                ? null
                                : PresenceStatus.aVerifier,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SummaryCard(
                          count: nonReconnus,
                          label: 'Non\nreconnus',
                          status: PresenceStatus.nonReconnu,
                          selected: _filtre == PresenceStatus.nonReconnu,
                          onTap: () => setState(
                            () => _filtre = _filtre == PresenceStatus.nonReconnu
                                ? null
                                : PresenceStatus.nonReconnu,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.ink,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.tune_rounded,
                          color: AppColors.saffron,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'd ≤ ${seuils.seuilBas.toStringAsFixed(2)} présent · ${seuils.seuilBas.toStringAsFixed(2)}–${seuils.seuilHaut.toStringAsFixed(2)} à vérifier · > ${seuils.seuilHaut.toStringAsFixed(2)} non reconnu',
                            style: AppText.mono(11, color: AppColors.paper),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (visibles.isEmpty)
                    const EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'Rien ici',
                      message: 'Aucun étudiant dans cette catégorie.',
                    )
                  else
                    for (final m in visibles)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _MatchCard(
                          match: m,
                          statut: st.statuts[m.etudiant.id] ?? m.statut,
                          enrole:
                              m.etudiant.enroleVisage ||
                              enrolesSession.contains(m.etudiant.id),
                          onSet: (s) {
                            HapticFeedback.selectionClick();
                            notifier.marquer(m.etudiant.id, s);
                          },
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        // Validation possible seulement quand chaque étudiant est présent
        // ou absent : les cas à vérifier et non reconnus sont tranchés
        // par le professeur.
        child: aVerifier > 0
            ? PrimaryButton(
                label: 'Résolvez $aVerifier cas à vérifier',
                icon: Icons.help_outline_rounded,
                onPressed: () =>
                    setState(() => _filtre = PresenceStatus.aVerifier),
                color: AppColors.saffron,
                foreground: AppColors.ink,
              )
            : nonReconnus > 0
            // Décision explicite du professeur, jamais automatique.
            ? PrimaryButton(
                label: 'Marquer les $nonReconnus non reconnus absents',
                icon: Icons.person_off_rounded,
                onPressed: () {
                  for (final m in st.matches) {
                    if (st.statuts[m.etudiant.id] ==
                        PresenceStatus.nonReconnu) {
                      notifier.marquer(m.etudiant.id, PresenceStatus.absent);
                    }
                  }
                },
                color: AppColors.saffron,
                foreground: AppColors.ink,
              )
            : PrimaryButton(
                label:
                    'Valider · ${st.presents} présents / ${st.absents} absents',
                icon: Icons.check_rounded,
                loading: _busy,
                onPressed: _busy ? null : _valider,
              ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.count,
    required this.label,
    required this.status,
    required this.selected,
    required this.onTap,
  });

  final int count;
  final String label;
  final PresenceStatus status;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = presenceStyle(status);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? style.fg : style.bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              style.icon,
              color: selected ? Colors.white : style.fg,
              size: 20,
            ),
            const SizedBox(height: 10),
            TweenAnimationBuilder<int>(
              tween: IntTween(begin: 0, end: count),
              duration: const Duration(milliseconds: 700),
              builder: (context, v, _) => Text(
                '$v',
                style: AppText.display(
                  30,
                  color: selected ? Colors.white : AppColors.ink,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppText.body(
                11.5,
                weight: FontWeight.w700,
                color: selected ? Colors.white : style.fg,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({
    required this.match,
    required this.statut,
    required this.enrole,
    required this.onSet,
  });

  final FaceMatch match;
  final PresenceStatus statut;
  final bool enrole;
  final ValueChanged<PresenceStatus> onSet;

  @override
  Widget build(BuildContext context) {
    final e = match.etudiant;
    final style = presenceStyle(statut);
    final conf = match.confiance;

    return Panel(
      padding: const EdgeInsets.all(14),
      borderColor: statut == PresenceStatus.aVerifier
          ? AppColors.saffron
          : AppColors.line,
      child: Column(
        children: [
          Row(
            children: [
              _FaceThumb(etudiant: e, color: style.fg),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.nomComplet,
                      style: AppText.body(15, weight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    if (match.distance != null && conf != null) ...[
                      Row(
                        children: [
                          Expanded(
                            child: SlimProgress(
                              value: conf / 100,
                              color: style.fg,
                              height: 5,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$conf%',
                            style: AppText.mono(
                              11.5,
                              color: AppColors.ink,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'd = ${match.distance!.toStringAsFixed(2)} · ${e.matricule}',
                        style: AppText.mono(10.5, color: AppColors.inkMuted),
                      ),
                    ] else
                      Text(
                        enrole
                            ? 'Aucun visage correspondant'
                            : 'Non enrôlé · aucune empreinte',
                        style: AppText.body(12, color: AppColors.inkSoft),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusChip.presence(statut, dense: true),
            ],
          ),
          if (statut == PresenceStatus.aVerifier) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _MiniButton(
                    label: 'Absent',
                    icon: Icons.close_rounded,
                    color: AppColors.terracotta,
                    onTap: () => onSet(PresenceStatus.absent),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniButton(
                    label: 'C\'est bien ${e.prenom}',
                    icon: Icons.check_rounded,
                    color: AppColors.palm,
                    filled: true,
                    onTap: () => onSet(PresenceStatus.present),
                  ),
                ),
              ],
            ),
          ] else if (statut == PresenceStatus.nonReconnu) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _MiniButton(
                    label: 'Absent',
                    icon: Icons.close_rounded,
                    color: AppColors.terracotta,
                    onTap: () => onSet(PresenceStatus.absent),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniButton(
                    label: 'Marquer présent',
                    icon: Icons.person_add_alt_1_rounded,
                    color: AppColors.palm,
                    onTap: () => onSet(PresenceStatus.present),
                  ),
                ),
              ],
            ),
          ] else if (statut == PresenceStatus.absent) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: _MiniButton(
                label: 'Marquer présent',
                icon: Icons.person_add_alt_1_rounded,
                color: AppColors.palm,
                onTap: () => onSet(PresenceStatus.present),
              ),
            ),
          ] else ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: _MiniButton(
                label: 'Marquer absent',
                icon: Icons.person_remove_alt_1_rounded,
                color: AppColors.terracotta,
                onTap: () => onSet(PresenceStatus.absent),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FaceThumb extends StatelessWidget {
  const _FaceThumb({required this.etudiant, required this.color});

  final Etudiant etudiant;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 52,
      height: 52,
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: InitialsAvatar(
                initiales: etudiant.initiales,
                index: etudiant.avatarIndex,
                size: 44,
              ),
            ),
          ),
          Positioned.fill(child: CustomPaint(painter: _BracketPainter(color))),
        ],
      ),
    );
  }
}

class _BracketPainter extends CustomPainter {
  _BracketPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final r = (Offset.zero & size).deflate(1.5);
    const l = 11.0;
    canvas.drawLine(r.topLeft, r.topLeft + const Offset(l, 0), p);
    canvas.drawLine(r.topLeft, r.topLeft + const Offset(0, l), p);
    canvas.drawLine(r.topRight, r.topRight + const Offset(-l, 0), p);
    canvas.drawLine(r.topRight, r.topRight + const Offset(0, l), p);
    canvas.drawLine(r.bottomLeft, r.bottomLeft + const Offset(l, 0), p);
    canvas.drawLine(r.bottomLeft, r.bottomLeft + const Offset(0, -l), p);
    canvas.drawLine(r.bottomRight, r.bottomRight + const Offset(-l, 0), p);
    canvas.drawLine(r.bottomRight, r.bottomRight + const Offset(0, -l), p);
  }

  @override
  bool shouldRepaint(covariant _BracketPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _MiniButton extends StatelessWidget {
  const _MiniButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? color : color.fade(0.1),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: filled ? Colors.white : color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(
                    13,
                    weight: FontWeight.w800,
                    color: filled ? Colors.white : color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
