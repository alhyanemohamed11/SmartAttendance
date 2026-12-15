import 'package:camera/camera.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import 'dart:typed_data';

import 'f9_cleanup_stub.dart' if (dart.library.io) 'f9_cleanup_io.dart';

import '../network/api_client.dart';

// Les images compressées restent en mémoire, jamais dans Firestore.
class F9Camera extends StatefulWidget {
  const F9Camera({super.key, required this.onPhoto, this.showButton = true});

  final bool showButton;
  final ValueChanged<Uint8List> onPhoto;
  @override
  F9CameraState createState() => F9CameraState();
}

class F9CameraState extends State<F9Camera> with WidgetsBindingObserver {
  CameraController? _camera;
  String? _error;
  bool _busy = false;
  int _generation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  Future<void> _open() async {
    final generation = ++_generation;
    CameraController? c;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('Aucune caméra disponible');
      c = CameraController(
        cameras.first,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await c.initialize();
      if (!mounted || generation != _generation) {
        await c.dispose();
        return;
      }
      setState(() {
        _camera = c;
        _error = null;
      });
    } catch (_) {
      await c?.dispose();
      if (mounted && generation == _generation)
        setState(
          () => _error = 'Caméra indisponible. Vérifiez les permissions.',
        );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _generation++;
      final c = _camera;
      _camera = null;
      c?.dispose();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed && _camera == null) {
      _open();
    }
  }

  Future<void> capture() async {
    final c = _camera;
    if (_busy) return;
    if (c == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Caméra non disponible.')));
      return;
    }
    setState(() => _busy = true);
    XFile? file;
    try {
      file = await c.takePicture();
      final decoded = img.decodeImage(await file.readAsBytes());
      if (decoded == null) throw StateError('Image invalide');
      final oriented = img.bakeOrientation(decoded);
      final resized = oriented.width > 1600 || oriented.height > 1600
          ? img.copyResize(
              oriented,
              width: oriented.width >= oriented.height ? 1600 : null,
              height: oriented.height > oriented.width ? 1600 : null,
            )
          : oriented;
      if (mounted)
        widget.onPhoto(Uint8List.fromList(img.encodeJpg(resized, quality: 80)));
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Capture impossible. Réessayez.')),
        );
    } finally {
      if (file != null) await cleanupCapture(file.path);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _generation++;
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _camera;
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.white)),
            TextButton(
              onPressed: () {
                setState(() => _error = null);
                _open();
              },
              child: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }
    if (c == null) return const Center(child: CircularProgressIndicator());
    return Column(
      children: [
        Expanded(child: Center(child: CameraPreview(c))),
        if (widget.showButton)
          FilledButton.icon(
            onPressed: _busy ? null : capture,
            icon: const Icon(Icons.camera_alt),
            label: const Text('Capturer'),
          ),
      ],
    );
  }
}

Future<dynamic> envoyerPhotosF9(
  ApiClient api,
  String id,
  List<Uint8List> photos, {
  required bool enrolement,
}) {
  if (photos.isEmpty || photos.length > 5)
    throw ArgumentError('1 à 5 photos requises');
  final form = FormData();
  form.fields.add(MapEntry(enrolement ? 'etudiant_id' : 'seance_id', id));
  if (enrolement) form.fields.add(const MapEntry('consentement', 'true'));
  for (var i = 0; i < photos.length; i++) {
    form.files.add(
      MapEntry(
        'photos',
        MultipartFile.fromBytes(
          photos[i],
          filename: 'photo_$i.jpg',
          contentType: DioMediaType('image', 'jpeg'),
        ),
      ),
    );
  }
  return api.postMultipart(
    enrolement ? '/api/enrolement/visage' : '/api/reconnaissance',
    formData: form,
  );
}
