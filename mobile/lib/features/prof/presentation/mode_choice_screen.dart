import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';
import '../application/appel_controller.dart';

class ModeChoiceScreen extends ConsumerStatefulWidget {
  const ModeChoiceScreen({super.key, required this.seanceId});

  final String seanceId;

  @override
  ConsumerState<ModeChoiceScreen> createState() => _ModeChoiceScreenState();
}

class _ModeChoiceScreenState extends ConsumerState<ModeChoiceScreen> {
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    // Sécurité : si l'écran est ouvert directement, on initialise l'appel.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _charger();
    });
  }

  Future<void> _charger() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(appelControllerProvider.notifier).charger(widget.seanceId);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _continuer(AppelState st) {
    HapticFeedback.mediumImpact();
    final id = widget.seanceId;
    switch (st.mode) {
      case AppelMode.manuel:
        context.push('/prof/appel/$id/manuel');
      case AppelMode.visage:
        ref.read(appelControllerProvider.notifier).reinitialiserPhotos();
        context.push(
          st.simulerPanne
              ? '/prof/appel/$id/ia-indisponible'
              : '/prof/appel/$id/camera',
        );
      case AppelMode.voix:
        ref.read(appelControllerProvider.notifier).preparerAppelVoix();
        context.push('/prof/appel/$id/voix');
      case AppelMode.combine:
        showToast(
          context,
          'Disponible après stabilisation du parcours facial.',
          icon: Icons.construction_rounded,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _error != null)
      return Scaffold(
        appBar: AppBar(title: const Text('Mode d’appel')),
        body: Center(
          child: _loading
              ? const CircularProgressIndicator()
              : TextButton(
                  onPressed: _charger,
                  child: Text('$_error — Réessayer'),
                ),
        ),
      );
    final st = ref.watch(appelControllerProvider);
    final notifier = ref.read(appelControllerProvider.notifier);
    final s = st.seance;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppTopBar(
              title: 'Mode d\'appel',
              subtitle: 'Comment voulez-vous faire l\'appel ?',
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  if (s != null) _SeanceRecap(seance: s),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _ModeCard(
                          mode: AppelMode.visage,
                          title: 'Visage',
                          subtitle: '1 à 5 photos de la salle, l\'IA propose',
                          selected: st.mode == AppelMode.visage,
                          recommended: true,
                          onTap: () => notifier.choisirMode(AppelMode.visage),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _ModeCard(
                          mode: AppelMode.manuel,
                          title: 'Manuel',
                          subtitle:
                              'Liste ou mode rafale, glisser pour marquer',
                          selected: st.mode == AppelMode.manuel,
                          onTap: () => notifier.choisirMode(AppelMode.manuel),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _ModeCard(
                          mode: AppelMode.voix,
                          title: 'Voix',
                          subtitle: 'Appel continu · noms et réponses',
                          selected: st.mode == AppelMode.voix,
                          onTap: () => notifier.choisirMode(AppelMode.voix),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _ModeCard(
                          mode: AppelMode.combine,
                          title: 'Combiné',
                          subtitle: 'Visage + voix',
                          selected: false,
                          disabled: true,
                          onTap: () {},
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const InfoBanner(
                    icon: Icons.verified_user_outlined,
                    text: 'L\'IA propose, vous validez. Les photos de la salle sont supprimées juste après l\'analyse.',
                  ),
                  const SizedBox(height: 14),
                  Panel(
                    padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.science_outlined,
                          color: AppColors.inkSoft,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Mode démo',
                                style: AppText.body(
                                  14,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Simuler une panne du service IA',
                                style: AppText.body(
                                  12,
                                  color: AppColors.inkSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: st.simulerPanne,
                          activeTrackColor: AppColors.terracotta,
                          onChanged: notifier.setSimulerPanne,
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
      bottomNavigationBar: BottomActionBar(
        child: PrimaryButton(
          label: st.mode == AppelMode.visage
              ? 'Ouvrir la caméra'
              : 'Commencer l\'appel',
          icon: st.mode == AppelMode.visage
              ? Icons.photo_camera_rounded
              : Icons.arrow_forward_rounded,
          onPressed: () => _continuer(st),
        ),
      ),
    );
  }
}

class _SeanceRecap extends StatelessWidget {
  const _SeanceRecap({required this.seance});

  final Seance seance;

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.majorelleSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.class_outlined, color: AppColors.majorelle),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  seance.module,
                  style: AppText.display(19),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  '${seance.groupe} · ${seance.salle} · ${heure(seance.debut)}',
                  style: AppText.body(13, color: AppColors.inkSoft),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Column(
            children: [
              Text('${seance.effectif}', style: AppText.display(22)),
              Text(
                'inscrits',
                style: AppText.body(11, color: AppColors.inkMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.mode,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.disabled = false,
    this.recommended = false,
  });

  final AppelMode mode;
  final String title;
  final String subtitle;
  final bool selected;
  final bool disabled;
  final bool recommended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = disabled
        ? AppColors.inkMuted
        : (selected ? Colors.white : AppColors.ink);
    return Opacity(
      opacity: disabled ? 0.6 : 1,
      child: GestureDetector(
        onTap: disabled
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap();
              },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          height: 168,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected ? AppColors.majorelle : AppColors.paper,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: selected ? AppColors.majorelle : AppColors.line,
              width: 1.4,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.majorelle.fade(0.3),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : const [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: selected
                          ? Colors.white.fade(0.16)
                          : AppColors.sand,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      modeIcon(mode),
                      color: selected ? AppColors.saffron : fg,
                    ),
                  ),
                  const Spacer(),
                  if (disabled)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.saffronSoft,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        'Bientôt',
                        style: AppText.body(
                          11,
                          weight: FontWeight.w800,
                          color: AppColors.saffronDark,
                        ),
                      ),
                    )
                  else if (selected)
                    const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.saffron,
                    )
                  else if (recommended)
                    Text(
                      'IA',
                      style: AppText.mono(
                        11,
                        color: AppColors.majorelle,
                        weight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
              const Spacer(),
              Text(title, style: AppText.display(21, color: fg)),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: AppText.body(
                  12.5,
                  color: selected ? Colors.white70 : AppColors.inkSoft,
                  height: 1.3,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
