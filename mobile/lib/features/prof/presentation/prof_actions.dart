import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/mock/mock_data.dart';
import '../../../core/models/models.dart';
import '../../../core/widgets/common.dart';
import '../application/appel_controller.dart';

/// Point d'entrée unique pour ouvrir l'appel d'une séance.
void ouvrirSeance(BuildContext context, WidgetRef ref, Seance s) {
  if (s.validee) {
    showToast(
      context,
      'Appel déjà validé · ${s.presents}/${s.effectif} présents',
    );
    return;
  }
  final today = DateTime.now();
  if (!MockData.memeJour(s.debut, today) && s.debut.isAfter(today)) {
    showToast(
      context,
      'Séance à venir : l\'appel s\'ouvrira le jour même.',
      icon: Icons.schedule_rounded,
    );
    return;
  }
  ref.read(appelControllerProvider.notifier).demarrer(s);
  context.push('/prof/appel/${s.id}/mode');
}
