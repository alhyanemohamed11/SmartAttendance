import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../application/appel_controller.dart';

/// Repli prévu par le cahier des charges : réponse 503 → appel manuel.
class IaIndisponibleScreen extends ConsumerWidget {
  const IaIndisponibleScreen({super.key, required this.seanceId});

  final String seanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppTopBar(title: 'Reconnaissance faciale'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
                children: [
                  Center(
                    child: Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        color: AppColors.terracottaSoft,
                        borderRadius: BorderRadius.circular(40),
                      ),
                      child: const Icon(
                        Icons.cloud_off_rounded,
                        size: 56,
                        color: AppColors.terracotta,
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                  Text(
                    'Service IA indisponible',
                    textAlign: TextAlign.center,
                    style: AppText.display(30),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Le moteur de reconnaissance ne répond pas pour le moment. Pas d\'inquiétude : vous pouvez faire l\'appel manuellement, rien n\'est perdu.',
                    textAlign: TextAlign.center,
                    style: AppText.body(
                      15,
                      color: AppColors.inkSoft,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.ink,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'HTTP 503 · face_engine unavailable',
                        style: AppText.mono(12, color: AppColors.saffron),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PrimaryButton(
              label: 'Passer à l\'appel manuel',
              icon: Icons.checklist_rounded,
              onPressed: () {
                ref
                    .read(appelControllerProvider.notifier)
                    .choisirMode(AppelMode.manuel);
                context.pushReplacement('/prof/appel/$seanceId/manuel');
              },
            ),
            const SizedBox(height: 10),
            SecondaryButton(
              label: 'Réessayer',
              icon: Icons.refresh_rounded,
              onPressed: () {
                ref
                    .read(appelControllerProvider.notifier)
                    .setSimulerPanne(false);
                context.pushReplacement('/prof/appel/$seanceId/camera');
              },
            ),
          ],
        ),
      ),
    );
  }
}
