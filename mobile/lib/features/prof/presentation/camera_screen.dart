
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/camera/f9_video_screen.dart';
import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';
import '../../../core/widgets/classroom_painter.dart';
import '../../../core/widgets/common.dart';

import '../application/appel_controller.dart';
import '../data/reconnaissance_mapper.dart';

class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({
    super.key,
    required this.seanceId,
  });

  final String seanceId;

  @override
  ConsumerState<CameraScreen> createState() =>
      _CameraScreenState();
}

class _CameraScreenState
    extends ConsumerState<CameraScreen> {
  bool _videoReady = false;

  /// Mode réel : applique les propositions du backend puis ouvre les
  /// résultats, où le professeur vérifie avant de valider.
  Future<void> _appliquerReconnaissance(Reconnaissance r) async {
    final notifier = ref.read(appelControllerProvider.notifier);
    try {
      if (ref.read(appelControllerProvider).seance?.id != widget.seanceId ||
          notifier.etudiants.isEmpty) {
        await notifier.charger(widget.seanceId);
      }
      // Refuse tout étudiant extérieur, doublon ou statut absent.
      notifier.appliquerAnalyse(
        convertirReconnaissance(r, notifier.etudiants),
      );
      notifier.choisirMode(AppelMode.visage);
    } catch (_) {
      if (mounted) {
        showToast(
          context,
          'Résultat IA invalide : utilisez l’appel manuel.',
          icon: Icons.error_outline_rounded,
        );
      }
      return;
    }
    if (!mounted) return;
    context.pushReplacement('/prof/appel/${widget.seanceId}/resultats');
  }

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.useMock) {
      return F9VideoScreen(
        seanceId: widget.seanceId,
        onReconnaissance: _appliquerReconnaissance,
        onIaIndisponible: () => context.pushReplacement(
          '/prof/appel/${widget.seanceId}/ia-indisponible',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vidéo de la salle'),
      ),

      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Expanded(
                child: SizedBox.expand(
                  child: CustomPaint(
                    painter: ClassroomPainter(
                      variant: 0,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              const Text('Mode simulation'),

              const SizedBox(height: 12),

              Text(
                _videoReady
                    ? 'Vidéo simulée prête'
                    : 'Aucune vidéo enregistrée',
              ),

              const SizedBox(height: 16),

              FilledButton.icon(
                onPressed: () {
                  ref
                      .read(
                        appelControllerProvider.notifier,
                      )
                      .reinitialiserPhotos();

                  ref
                      .read(
                        appelControllerProvider.notifier,
                      )
                      .ajouterPhoto();

                  setState(() => _videoReady = true);
                },
                icon: const Icon(Icons.videocam),
                label: const Text(
                  'Simuler un enregistrement',
                ),
              ),

              if (_videoReady)
                FilledButton.icon(
                  onPressed: () {
                    context.pushReplacement(
                      '/prof/appel/'
                      '${widget.seanceId}/analyse',
                    );
                  },
                  icon: const Icon(Icons.analytics),
                  label: const Text('Analyser'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
