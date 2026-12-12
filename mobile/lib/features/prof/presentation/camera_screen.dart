import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/camera/f9_camera.dart';

import '../../../core/config/app_config.dart';
import '../../../core/camera/f9_capture_screen.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/classroom_painter.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/zellige.dart';
import '../application/appel_controller.dart';

/// Capture des photos de la salle.
/// Semaine 1 : aperçu simulé. Semaine 4 : package `camera` (aperçu réel,
/// compression JPEG 80 % / 1600 px, envoi multipart).
class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key, required this.seanceId});

  final String seanceId;

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  final _cameraKey = GlobalKey<F9CameraState>();
  final _images = <Uint8List>[];

  @override
  void initState() {
    super.initState();

    if (AppConfig.useMock) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(appelControllerProvider.notifier).reinitialiserPhotos();
        }
      });
    }
  }

  void _capture() {
    final st = ref.read(appelControllerProvider);
    if (st.photos >= 5) {
      showToast(
        context,
        '5 photos maximum par séance.',
        icon: Icons.info_outline_rounded,
      );
      return;
    }
    _cameraKey.currentState?.capture();
  }

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.useMock)
      return F9CaptureScreen(id: widget.seanceId, enrolement: false);
    final st = ref.watch(appelControllerProvider);
    final photos = st.photos;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // Aperçu réel de la caméra
            Positioned.fill(
              child: F9Camera(
                key: _cameraKey,
                showButton: false,
                onPhoto: (bytes) {
                  if (!mounted || _images.length >= 5) return;

                  setState(() => _images.add(bytes));

                  HapticFeedback.heavyImpact();
                  _flash.forward(from: 0);

                  ref.read(appelControllerProvider.notifier).ajouterPhoto();
                },
              ),
            ),
            // Viseur
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(26, 150, 26, 230),
                child: CustomPaint(
                  painter: CornerFramePainter(
                    color: Colors.white.fade(0.9),
                    length: 34,
                    stroke: 3.5,
                  ),
                ),
              ),
            ),
            // Flash
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _flash,
                  builder: (context, _) => ColoredBox(
                    color: Colors.white.fade(
                      (1 - _flash.value) * (_flash.isAnimating ? 0.85 : 0),
                    ),
                  ),
                ),
              ),
            ),
            // Haut
            SafeArea(
              child: Column(
                children: [
                  AppTopBar(
                    title: 'Photo de la salle',
                    subtitle: st.seance?.module,
                    dark: true,
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.fade(0.45),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '$photos / 5',
                        style: AppText.mono(
                          13,
                          color: Colors.white,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.fade(0.5),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.wb_sunny_outlined,
                          size: 18,
                          color: AppColors.saffron,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Visages visibles et bien éclairés. Variez les angles si la salle est grande.',
                            style: AppText.body(
                              12.5,
                              color: Colors.white,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Bas
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black.fade(0.85)],
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 30, 20, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 58,
                          child: photos == 0
                              ? Center(
                                  child: Text(
                                    'Prenez 1 à 5 photos',
                                    style: AppText.body(
                                      13,
                                      color: Colors.white70,
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: photos,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (context, i) => _Thumb(
                                    variant: i,
                                    bytes: i < _images.length
                                        ? _images[i]
                                        : null,
                                    onRemove: i == photos - 1
                                        ? () {
                                            if (_images.isNotEmpty) {
                                              setState(() {
                                                _images.removeLast();
                                              });
                                            }

                                            ref
                                                .read(
                                                  appelControllerProvider
                                                      .notifier,
                                                )
                                                .retirerPhoto();
                                          }
                                        : null,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: _SmallGhostButton(
                                  icon: Icons.photo_library_outlined,
                                  onTap: () => showToast(
                                    context,
                                    'Import depuis la galerie : semaine 4.',
                                    icon: Icons.photo_library_outlined,
                                  ),
                                ),
                              ),
                            ),
                            _ShutterButton(onTap: _capture),
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: AnimatedOpacity(
                                  duration: const Duration(milliseconds: 200),
                                  opacity: photos > 0 ? 1 : 0.35,
                                  child: GestureDetector(
                                    onTap: photos > 0
                                        ? () => context.pushReplacement(
                                            '/prof/appel/${widget.seanceId}/analyse',
                                          )
                                        : null,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.saffron,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Analyser',
                                            style: AppText.body(
                                              13.5,
                                              weight: FontWeight.w800,
                                              color: AppColors.ink,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 18,
                                            color: AppColors.ink,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShutterButton extends StatefulWidget {
  const _ShutterButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_ShutterButton> createState() => _ShutterButtonState();
}

class _ShutterButtonState extends State<_ShutterButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      child: Container(
        width: 82,
        height: 82,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 4),
        ),
        child: AnimatedScale(
          scale: _down ? 0.86 : 1,
          duration: const Duration(milliseconds: 120),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}

class _SmallGhostButton extends StatelessWidget {
  const _SmallGhostButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return RoundIconButton(
      icon: icon,
      onTap: onTap,
      size: 50,
      background: Colors.white.fade(0.14),
      foreground: Colors.white,
      borderColor: Colors.white.fade(0.2),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.variant, this.bytes, this.onRemove});

  final Uint8List? bytes;

  final int variant;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 74,
          height: 56,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white, width: 2),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: bytes == null
                ? CustomPaint(painter: ClassroomPainter(variant: variant))
                : Image.memory(bytes!, fit: BoxFit.cover),
          ),
        ),
        if (onRemove != null)
          Positioned(
            right: -2,
            top: -2,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                width: 22,
                height: 22,
                decoration: const BoxDecoration(
                  color: AppColors.terracotta,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
