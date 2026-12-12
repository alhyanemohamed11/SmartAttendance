import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/zellige.dart';
import '../application/appel_controller.dart';

class ConfirmationScreen extends ConsumerWidget {
  const ConfirmationScreen({super.key, required this.seanceId});

  final String seanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(appelControllerProvider);
    final resultat = ref.read(appelControllerProvider.notifier).resultat;
    if (st.mode == AppelMode.manuel &&
        (resultat == null || resultat.seance.id != seanceId)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Confirmation')),
        body: Center(
          child: TextButton(
            onPressed: () => context.go('/prof'),
            child: const Text(
              'Aucune validation confirmée. Retour à l’accueil',
            ),
          ),
        ),
      );
    }
    final duree = st.debut == null
        ? null
        : DateTime.now().difference(st.debut!);
    final dureeTxt = duree == null
        ? '—'
        : (duree.inMinutes == 0
              ? '${duree.inSeconds} s'
              : '${duree.inMinutes} min ${duree.inSeconds % 60} s');
    final viaIa = st.mode == AppelMode.visage;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: ZelligePainter(
                color: AppColors.palm.fade(0.06),
                cell: 60,
              ),
            ),
          ),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
              children: [
                Center(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.elasticOut,
                    builder: (context, v, child) =>
                        Transform.scale(scale: v, child: child),
                    child: Container(
                      width: 116,
                      height: 116,
                      decoration: BoxDecoration(
                        color: AppColors.palm,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.palm.fade(0.35),
                            blurRadius: 30,
                            offset: const Offset(0, 14),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 64,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                Text(
                  'Appel validé',
                  textAlign: TextAlign.center,
                  style: AppText.display(34),
                ),
                const SizedBox(height: 8),
                Text(
                  st.seance == null
                      ? ''
                      : '${st.seance!.module} · ${st.seance!.groupe}',
                  textAlign: TextAlign.center,
                  style: AppText.body(15, color: AppColors.inkSoft),
                ),
                const SizedBox(height: 26),
                Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        value: '${resultat?.presents ?? st.presents}',
                        label: 'Présents',
                        icon: Icons.check_rounded,
                        accent: AppColors.palm,
                        accentSoft: AppColors.palmSoft,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatTile(
                        value: '${resultat?.absents ?? st.absents}',
                        label: 'Absents',
                        icon: Icons.close_rounded,
                        accent: AppColors.terracotta,
                        accentSoft: AppColors.terracottaSoft,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatTile(
                        value: dureeTxt,
                        label: 'Durée de l\'appel',
                        icon: Icons.timer_outlined,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Panel(
                  child: Column(
                    children: [
                      const _Check('Présences et absences enregistrées'),
                      if (viaIa)
                        const _Check(
                          'Photos temporaires supprimées du serveur',
                        ),
                      _Check(
                        '${resultat?.notificationsEnvoyees ?? st.absents} notification(s) enregistrée(s)',
                      ),
                      const _Check('Action journalisée', last: true),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                PrimaryButton(
                  label: 'Retour à l\'accueil',
                  icon: Icons.home_rounded,
                  onPressed: () => context.go('/prof'),
                ),
                const SizedBox(height: 10),
                SecondaryButton(
                  label: 'Voir l\'historique',
                  icon: Icons.history_rounded,
                  onPressed: () => context.go('/prof/historique'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check(this.text, {this.last = false});

  final String text;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppColors.palmSoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 16,
              color: AppColors.palm,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: AppText.body(14, weight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
