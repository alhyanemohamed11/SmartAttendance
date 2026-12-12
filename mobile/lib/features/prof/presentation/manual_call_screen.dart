import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../application/appel_controller.dart';

enum _Filtre { tous, presents, absents }

class ManualCallScreen extends ConsumerStatefulWidget {
  const ManualCallScreen({super.key, required this.seanceId});

  final String seanceId;

  @override
  ConsumerState<ManualCallScreen> createState() => _ManualCallScreenState();
}

class _ManualCallScreenState extends ConsumerState<ManualCallScreen> {
  bool _rafale = false;
  bool _busy = false;
  bool _ready = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _charger();
    });
  }

  Future<void> _charger() async {
    setState(() {
      _ready = false;
      _error = null;
    });
    try {
      final c = ref.read(appelControllerProvider.notifier);
      await c.charger(widget.seanceId);
      c.choisirMode(AppelMode.manuel);
      if (mounted) setState(() => _ready = true);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _sauvegarder() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(appelControllerProvider.notifier).sauvegarder();
      if (mounted) showToast(context, 'Brouillon enregistré');
    } catch (e) {
      if (mounted) showToast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  _Filtre _filtre = _Filtre.tous;
  String _query = '';

  // Mode rafale
  int _index = 0;
  Offset _drag = Offset.zero;

  List<Etudiant> get _etudiants {
    return ref.read(appelControllerProvider.notifier).etudiants;
  }

  void _decider(Etudiant e, bool present) {
    HapticFeedback.mediumImpact();
    ref
        .read(appelControllerProvider.notifier)
        .marquer(
          e.id,
          present ? PresenceStatus.present : PresenceStatus.absent,
        );
    setState(() {
      _index++;
      _drag = Offset.zero;
    });
  }

  Future<void> _valider() async {
    final st = ref.read(appelControllerProvider);
    final ok = await showAppSheet<bool>(
      context,
      (ctx) =>
          ConfirmValidationSheet(presents: st.presents, absents: st.absents),
    );
    if (ok != true || !mounted) return;
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(appelControllerProvider.notifier).validerManuel();
      if (mounted) context.go('/prof/appel/${widget.seanceId}/confirmation');
    } catch (e) {
      if (mounted) showToast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready)
      return Scaffold(
        appBar: AppBar(title: const Text('Appel manuel')),
        body: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : TextButton(
                  onPressed: _charger,
                  child: Text('$_error — Réessayer'),
                ),
        ),
      );
    final st = ref.watch(appelControllerProvider);
    final tous = _etudiants;
    final q = _query.toLowerCase();
    final visibles = tous.where((e) {
      final present = st.statuts[e.id] == PresenceStatus.present;
      if (_filtre == _Filtre.presents && !present) return false;
      if (_filtre == _Filtre.absents && present) return false;
      return q.isEmpty ||
          e.nomComplet.toLowerCase().contains(q) ||
          e.matricule.toLowerCase().contains(q);
    }).toList();

    return AbsorbPointer(
      absorbing: _busy,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              AppTopBar(
                title: 'Appel manuel',
                subtitle: st.seance == null
                    ? null
                    : '${st.seance!.module} · ${st.seance!.groupe}',
                trailing: _ModeToggle(
                  rafale: _rafale,
                  onChanged: (v) => setState(() {
                    _rafale = v;
                    _index = 0;
                    _drag = Offset.zero;
                  }),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: _CounterCard(
                  presents: st.presents,
                  total: st.total,
                  onToutPresent: () {
                    HapticFeedback.mediumImpact();
                    ref.read(appelControllerProvider.notifier).toutPresent();
                  },
                ),
              ),
              TextButton(
                onPressed: _sauvegarder,
                child: const Text('Enregistrer le brouillon'),
              ),
              if (st.statuts.values.any(
                (s) =>
                    s != PresenceStatus.present && s != PresenceStatus.absent,
              ))
                const Text(
                  'Tranchez tous les statuts incertains avant validation.',
                ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: _rafale
                      ? _buildRafale(tous, st)
                      : _buildListe(visibles, st),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: BottomActionBar(
          child: PrimaryButton(
            label:
                'Valider l\'appel · ${st.presents} présent${st.presents > 1 ? 's' : ''}',
            icon: Icons.check_rounded,
            onPressed: _valider,
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ Liste
  Widget _buildListe(List<Etudiant> visibles, AppelState st) {
    return Column(
      key: const ValueKey('liste'),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            style: AppText.body(15),
            decoration: InputDecoration(
              hintText: 'Rechercher un nom ou un matricule',
              hintStyle: AppText.body(14, color: AppColors.inkMuted),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppColors.inkMuted,
              ),
              filled: true,
              fillColor: AppColors.paper,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: AppColors.line),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: AppColors.line),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(
                  color: AppColors.majorelle,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        FilterBar(
          children: [
            FilterPill(
              label: 'Tous',
              selected: _filtre == _Filtre.tous,
              count: st.total,
              onTap: () => setState(() => _filtre = _Filtre.tous),
            ),
            FilterPill(
              label: 'Présents',
              selected: _filtre == _Filtre.presents,
              count: st.presents,
              onTap: () => setState(() => _filtre = _Filtre.presents),
            ),
            FilterPill(
              label: 'Absents',
              selected: _filtre == _Filtre.absents,
              count: st.absents,
              onTap: () => setState(() => _filtre = _Filtre.absents),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Row(
            children: [
              const Icon(
                Icons.swipe_rounded,
                size: 16,
                color: AppColors.inkMuted,
              ),
              const SizedBox(width: 6),
              Text(
                'Glissez → présent · ← absent',
                style: AppText.mono(11, color: AppColors.inkMuted),
              ),
            ],
          ),
        ),
        Expanded(
          child: visibles.isEmpty
              ? const EmptyState(
                  icon: Icons.person_search_rounded,
                  title: 'Aucun résultat',
                  message: 'Essayez un autre filtre ou une autre recherche.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                  itemCount: visibles.length,
                  itemBuilder: (context, i) {
                    final e = visibles[i];
                    final present = st.statuts[e.id] == PresenceStatus.present;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Dismissible(
                        key: ValueKey('m_${e.id}'),
                        confirmDismiss: (dir) async {
                          HapticFeedback.selectionClick();
                          ref
                              .read(appelControllerProvider.notifier)
                              .marquer(
                                e.id,
                                dir == DismissDirection.startToEnd
                                    ? PresenceStatus.present
                                    : PresenceStatus.absent,
                              );
                          return false;
                        },
                        background: const _SwipeBg(left: true),
                        secondaryBackground: const _SwipeBg(left: false),
                        child: _StudentRow(
                          etudiant: e,
                          present: present,
                          onToggle: () {
                            HapticFeedback.selectionClick();
                            ref
                                .read(appelControllerProvider.notifier)
                                .basculer(e.id);
                          },
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------------- Rafale
  Widget _buildRafale(List<Etudiant> tous, AppelState st) {
    if (_index >= tous.length) {
      return Center(
        key: const ValueKey('fin'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.celebration_rounded,
                size: 56,
                color: AppColors.saffron,
              ),
              const SizedBox(height: 14),
              Text(
                'Tout le monde est passé !',
                style: AppText.display(24),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                '${st.presents} présents · ${st.absents} absents',
                style: AppText.body(15, color: AppColors.inkSoft),
              ),
              const SizedBox(height: 18),
              TextButton.icon(
                onPressed: () => setState(() => _rafale = false),
                icon: const Icon(Icons.list_rounded),
                label: const Text('Revoir la liste'),
              ),
            ],
          ),
        ),
      );
    }
    final e = tous[_index];
    final next = _index + 1 < tous.length ? tous[_index + 1] : null;
    final progress = (_drag.dx / 120).clamp(-1.0, 1.0).toDouble();

    return Padding(
      key: const ValueKey('rafale'),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Column(
        children: [
          Text(
            '${_index + 1} / ${tous.length}',
            style: AppText.mono(
              13,
              color: AppColors.inkSoft,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (next != null)
                  Transform.scale(
                    scale: 0.92,
                    child: Opacity(
                      opacity: 0.6,
                      child: _BigCard(etudiant: next),
                    ),
                  ),
                GestureDetector(
                  onPanUpdate: (d) => setState(() => _drag += d.delta),
                  onPanEnd: (_) {
                    if (_drag.dx > 110) {
                      _decider(e, true);
                    } else if (_drag.dx < -110) {
                      _decider(e, false);
                    } else {
                      setState(() => _drag = Offset.zero);
                    }
                  },
                  child: Transform.translate(
                    offset: _drag,
                    child: Transform.rotate(
                      angle: _drag.dx / 900,
                      child: _BigCard(etudiant: e, verdict: progress),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _RoundAction(
                  icon: Icons.close_rounded,
                  label: 'Absent',
                  color: AppColors.terracotta,
                  onTap: () => _decider(e, false),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _RoundAction(
                  icon: Icons.check_rounded,
                  label: 'Présent',
                  color: AppColors.palm,
                  onTap: () => _decider(e, true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.rafale, required this.onChanged});

  final bool rafale;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, bool value) => GestureDetector(
      onTap: () => onChanged(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: rafale == value ? AppColors.ink : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          icon,
          size: 20,
          color: rafale == value ? AppColors.saffron : AppColors.inkSoft,
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.view_list_rounded, false),
          btn(Icons.style_rounded, true),
        ],
      ),
    );
  }
}

class _CounterCard extends StatelessWidget {
  const _CounterCard({
    required this.presents,
    required this.total,
    required this.onToutPresent,
  });

  final int presents;
  final int total;
  final VoidCallback onToutPresent;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    TweenAnimationBuilder<int>(
                      tween: IntTween(begin: 0, end: presents),
                      duration: const Duration(milliseconds: 400),
                      builder: (context, v, _) => Text(
                        '$v',
                        style: AppText.display(34, color: AppColors.palm),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4, left: 4),
                      child: Text(
                        '/ $total présents',
                        style: AppText.body(
                          14,
                          color: AppColors.inkSoft,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SlimProgress(
                  value: total == 0 ? 0.0 : presents / total,
                  color: AppColors.palm,
                  height: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          TextButton(
            onPressed: onToutPresent,
            child: const Text('Tous\nprésents', textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

class _StudentRow extends StatelessWidget {
  const _StudentRow({
    required this.etudiant,
    required this.present,
    required this.onToggle,
  });

  final Etudiant etudiant;
  final bool present;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      radius: 18,
      onTap: onToggle,
      child: Row(
        children: [
          InitialsAvatar(
            initiales: etudiant.initiales,
            index: etudiant.avatarIndex,
            size: 42,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  etudiant.nomComplet,
                  style: AppText.body(15, weight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(etudiant.matricule, style: AppText.mono(11.5)),
              ],
            ),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            width: 92,
            height: 36,
            decoration: BoxDecoration(
              color: present ? AppColors.palm : AppColors.terracottaSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  present ? Icons.check_rounded : Icons.close_rounded,
                  size: 16,
                  color: present ? Colors.white : AppColors.terracotta,
                ),
                const SizedBox(width: 4),
                Text(
                  present ? 'Présent' : 'Absent',
                  style: AppText.body(
                    13,
                    weight: FontWeight.w800,
                    color: present ? Colors.white : AppColors.terracotta,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SwipeBg extends StatelessWidget {
  const _SwipeBg({required this.left});

  final bool left;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: left ? AppColors.palm : AppColors.terracotta,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 22),
      alignment: left ? Alignment.centerLeft : Alignment.centerRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            left ? Icons.check_rounded : Icons.close_rounded,
            color: Colors.white,
          ),
          const SizedBox(width: 6),
          Text(
            left ? 'Présent' : 'Absent',
            style: AppText.body(
              14,
              weight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _BigCard extends StatelessWidget {
  const _BigCard({required this.etudiant, this.verdict = 0});

  final Etudiant etudiant;

  /// -1 (absent) … 0 … 1 (présent) pendant le glissement.
  final double verdict;

  @override
  Widget build(BuildContext context) {
    final presentO = verdict > 0 ? verdict : 0.0;
    final absentO = verdict < 0 ? -verdict : 0.0;
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxHeight: 420),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color:
              Color.lerp(
                AppColors.line,
                verdict >= 0 ? AppColors.palm : AppColors.terracotta,
                verdict.abs(),
              ) ??
              AppColors.line,
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.fade(0.08),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InitialsAvatar(
                  initiales: etudiant.initiales,
                  index: etudiant.avatarIndex,
                  size: 120,
                ),
                const SizedBox(height: 22),
                Text(etudiant.prenom, style: AppText.display(34)),
                Text(
                  etudiant.nom,
                  style: AppText.display(34, weight: FontWeight.w400),
                ),
                const SizedBox(height: 10),
                Text(etudiant.matricule, style: AppText.mono(13)),
              ],
            ),
          ),
          Positioned(
            top: 24,
            left: 22,
            child: Opacity(
              opacity: presentO,
              child: const _Stamp(
                label: 'PRÉSENT',
                color: AppColors.palm,
                angle: -0.2,
              ),
            ),
          ),
          Positioned(
            top: 24,
            right: 22,
            child: Opacity(
              opacity: absentO,
              child: const _Stamp(
                label: 'ABSENT',
                color: AppColors.terracotta,
                angle: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.label, required this.color, required this.angle});

  final String label;
  final Color color;
  final double angle;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 3),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: AppText.mono(18, color: color, weight: FontWeight.w800),
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 58,
      child: OutlinedButton.icon(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color.fade(0.5), width: 1.6),
          backgroundColor: AppColors.paper,
        ),
        icon: Icon(icon),
        label: Text(label),
      ),
    );
  }
}

class ConfirmValidationSheet extends StatelessWidget {
  const ConfirmValidationSheet({
    super.key,
    required this.presents,
    required this.absents,
  });

  final int presents;
  final int absents;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Valider la liste ?', style: AppText.display(26)),
        const SizedBox(height: 8),
        Text(
          'Les présences seront enregistrées et les étudiants absents recevront une notification.',
          style: AppText.body(14, color: AppColors.inkSoft, height: 1.4),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: StatTile(
                value: '$presents',
                label: 'Présents',
                icon: Icons.check_rounded,
                accent: AppColors.palm,
                accentSoft: AppColors.palmSoft,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatTile(
                value: '$absents',
                label: 'Absents',
                icon: Icons.close_rounded,
                accent: AppColors.terracotta,
                accentSoft: AppColors.terracottaSoft,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          label: 'Confirmer et enregistrer',
          icon: Icons.lock_rounded,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Revenir à l\'appel'),
        ),
      ],
    );
  }
}
