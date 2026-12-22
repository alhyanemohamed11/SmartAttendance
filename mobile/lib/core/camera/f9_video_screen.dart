
import 'dart:async';

import 'package:camera/camera.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/api_models.dart';
import '../providers.dart';
import '../network/api_exception.dart';

import 'f9_cleanup_stub.dart'
    if (dart.library.io) 'f9_cleanup_io.dart';

class F9VideoScreen extends ConsumerStatefulWidget {
  const F9VideoScreen({
    super.key,
    required this.seanceId,
    this.onReconnaissance,
    this.onIaIndisponible,
  });

  final String seanceId;

  /// Appelé avec la réponse de `POST /api/reconnaissance` quand elle
  /// concerne bien cette séance (propositions, jamais d'absence).
  final ValueChanged<Reconnaissance>? onReconnaissance;

  /// Appelé sur une réponse 503 `service_ia_indisponible`.
  final VoidCallback? onIaIndisponible;

  @override
  ConsumerState<F9VideoScreen> createState() =>
      _F9VideoScreenState();
}

class _F9VideoScreenState
    extends ConsumerState<F9VideoScreen>
    with WidgetsBindingObserver {
  static const int maxSeconds = 15;
  static const int maxBytes = 30 * 1024 * 1024;

  CameraController? _camera;
  XFile? _video;
  Timer? _timer;

  int _seconds = 0;
  int _generation = 0;

  bool _recording = false;
  bool _busy = false;
  bool _sending = false;

  String? _error;
  String? _message;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
    _openCamera();
  }

  Future<void> _openCamera() async {
    final generation = ++_generation;
    CameraController? controller;

    try {
      final cameras = await availableCameras();

      if (cameras.isEmpty) {
        throw StateError('Aucune caméra disponible.');
      }

      final selected = cameras.firstWhere(
        (camera) =>
            camera.lensDirection ==
            CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      controller = CameraController(
        selected,
        ResolutionPreset.high,
        enableAudio: false,
      );

      await controller.initialize();

      if (!mounted || generation != _generation) {
        await controller.dispose();
        return;
      }

      setState(() {
        _camera = controller;
        _error = null;
      });
    } catch (_) {
      await controller?.dispose();

      if (mounted && generation == _generation) {
        setState(() {
          _error =
              'Caméra indisponible. Vérifiez les permissions.';
        });
      }
    }
  }

  Future<void> _startRecording() async {
    final camera = _camera;

    if (camera == null ||
        !camera.value.isInitialized ||
        _recording ||
        _busy ||
        _sending ||
        _video != null) {
      return;
    }

    final generation = _generation;

    setState(() {
      _busy = true;
      _seconds = 0;
      _message = null;
    });

    try {
      await camera.startVideoRecording();

      if (!mounted || generation != _generation) {
        return;
      }

      setState(() => _recording = true);

      _timer?.cancel();

      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (timer) {
          if (!mounted) {
            timer.cancel();
            return;
          }

          setState(() => _seconds++);

          if (_seconds >= maxSeconds) {
            timer.cancel();
            _stopRecording();
          }
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Impossible de démarrer la vidéo.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _stopRecording() async {
    final camera = _camera;

    if (camera == null ||
        !_recording ||
        _busy) {
      return;
    }

    final generation = _generation;

    _timer?.cancel();

    setState(() => _busy = true);

    XFile? file;

    try {
      file = await camera.stopVideoRecording();

      if (!mounted || generation != _generation) {
        await cleanupCapture(file.path);
        return;
      }

      final size = await file.length();

      if (size == 0 || size > maxBytes) {
        await cleanupCapture(file.path);

        if (mounted) {
          setState(() {
            _message =
                'Vidéo vide ou supérieure à 30 Mo.';
          });
        }

        return;
      }

      if (!mounted || generation != _generation) {
        await cleanupCapture(file.path);
        return;
      }

      setState(() {
        _video = file;
        _message = 'Vidéo prête à être envoyée.';
      });
    } catch (_) {
      if (file != null) {
        await cleanupCapture(file.path);
      }

      if (mounted) {
        setState(() {
          _message = 'Enregistrement impossible.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _recording = false;
          _busy = false;
        });
      }
    }
  }

  Future<void> _removeVideo() async {
    final video = _video;

    setState(() {
      _video = null;
      _seconds = 0;
      _message = null;
    });

    if (video != null) {
      await cleanupCapture(video.path);
    }
  }

  Future<void> _sendVideo() async {
    final video = _video;

    if (video == null || _sending || _busy) {
      return;
    }

    setState(() {
      _sending = true;
      _message = null;
    });

    try {
      final bytes = await video.readAsBytes();

      if (bytes.isEmpty || bytes.length > maxBytes) {
        throw StateError('Vidéo invalide.');
      }

      final form = FormData();

      form.fields.add(
        MapEntry('seance_id', widget.seanceId),
      );

      form.files.add(
        MapEntry(
          'video',
          MultipartFile.fromBytes(
            bytes,
            filename: 'classe.mp4',
            contentType: DioMediaType('video', 'mp4'),
          ),
        ),
      );

      final reponse = await ref.read(apiClientProvider).postMultipart(
        '/api/reconnaissance',
        formData: form,
        timeout: const Duration(seconds: 120),
      );

      // La vidéo n'est conservée nulle part après l'envoi.
      await cleanupCapture(video.path);
      if (!mounted) return;
      setState(() => _video = null);

      Reconnaissance? reconnaissance;
      try {
        if (reponse is Map) {
          reconnaissance = Reconnaissance.fromJson(
            Map<String, dynamic>.from(reponse),
          );
        }
      } catch (_) {
        reconnaissance = null;
      }

      if (reconnaissance == null ||
          reconnaissance.seanceId != widget.seanceId ||
          !reconnaissance.estDistance) {
        setState(() {
          _message = 'Réponse IA invalide. '
              'Recommencez ou utilisez l’appel manuel.';
        });
        return;
      }

      final suite = widget.onReconnaissance;
      if (suite == null) {
        setState(() => _message = 'Vidéo traitée.');
        return;
      }
      suite(reconnaissance);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isIaUnavailable && widget.onIaIndisponible != null) {
        widget.onIaIndisponible!();
        return;
      }
      setState(() {
        _message = e.isIaUnavailable
            ? 'Service IA indisponible. '
              'Utilisez l’appel manuel.'
            : e.message;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Impossible d’envoyer la vidéo.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  Future<void> _closeCamera() async {
    _generation++;
    _timer?.cancel();

    final camera = _camera;
    _camera = null;

    if (camera != null) {
      try {
        if (camera.value.isRecordingVideo) {
          final file =
              await camera.stopVideoRecording();

          await cleanupCapture(file.path);
        }
      } catch (_) {
        // La caméra peut déjà être indisponible.
      } finally {
        await camera.dispose();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(
    AppLifecycleState state,
  ) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _closeCamera();

      if (mounted) {
        setState(() {
          _recording = false;
          _busy = false;
        });
      }
    } else if (state == AppLifecycleState.resumed &&
        _camera == null) {
      _openCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _timer?.cancel();
    _closeCamera();

    final video = _video;

    if (video != null) {
      cleanupCapture(video.path);
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;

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
                child: _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!),
                            TextButton(
                              onPressed: _openCamera,
                              child: const Text(
                                'Réessayer',
                              ),
                            ),
                          ],
                        ),
                      )
                    : _video != null
                        ? const Center(
                            child: Column(
                              mainAxisSize:
                                  MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.video_file,
                                  size: 90,
                                ),
                                Text('Vidéo enregistrée'),
                              ],
                            ),
                          )
                        : camera == null
                            ? const Center(
                                child:
                                    CircularProgressIndicator(),
                              )
                            : Center(
                                child: CameraPreview(
                                  camera,
                                ),
                              ),
              ),

              const SizedBox(height: 16),

              Text(
                '$_seconds / $maxSeconds secondes',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              LinearProgressIndicator(
                value: (_seconds / maxSeconds)
                    .clamp(0.0, 1.0)
                    .toDouble(),
              ),

              const SizedBox(height: 16),

              if (_video == null)
                FilledButton.icon(
                  onPressed: _busy ||
                          _sending ||
                          camera == null
                      ? null
                      : _recording
                          ? _stopRecording
                          : _startRecording,
                  icon: Icon(
                    _recording
                        ? Icons.stop_circle
                        : Icons.videocam,
                  ),
                  label: Text(
                    _recording
                        ? 'Arrêter'
                        : 'Enregistrer la vidéo',
                  ),
                ),

              if (_video != null) ...[
                OutlinedButton.icon(
                  onPressed:
                      _sending ? null : _removeVideo,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Recommencer'),
                ),

                FilledButton.icon(
                  onPressed:
                      _sending ? null : _sendVideo,
                  icon: const Icon(Icons.send),
                  label: Text(
                    _sending
                        ? 'Analyse en cours…'
                        : 'Envoyer la vidéo',
                  ),
                ),
              ],

              if (_sending)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(),
                ),

              if (_message != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _message!,
                    textAlign: TextAlign.center,
                  ),
                ),

              TextButton(
                onPressed: _sending || _busy
                    ? null
                    : () => Navigator.of(context).pop(),
                child: const Text('Retour'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
