
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/camera/f9_video_screen.dart';
import '../../../core/widgets/classroom_painter.dart';

import '../application/appel_controller.dart';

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

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.useMock) {
      return F9VideoScreen(
        seanceId: widget.seanceId,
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
