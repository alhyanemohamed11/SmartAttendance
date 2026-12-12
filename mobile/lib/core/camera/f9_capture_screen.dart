import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import 'f9_camera.dart';

class F9CaptureScreen extends ConsumerStatefulWidget {
  const F9CaptureScreen({
    super.key,
    required this.id,
    required this.enrolement,
  });
  final String id;
  final bool enrolement;
  @override
  ConsumerState<F9CaptureScreen> createState() => _F9CaptureScreenState();
}

class _F9CaptureScreenState extends ConsumerState<F9CaptureScreen> {
  final _photos = <Uint8List>[];
  bool _consent = false, _sending = false;
  String? _message;
  Future<void> _send() async {
    setState(() {
      _sending = true;
      _message = null;
    });
    try {
      await envoyerPhotosF9(
        ref.read(apiClientProvider),
        widget.id,
        _photos,
        enrolement: widget.enrolement,
      );
      if (mounted)
        setState(() {
          _photos.clear();
          _message = 'Réponse reçue. Service IA non validé : aucun résultat de présence ou enrôlement confirmé par cet écran.';
        });
    } catch (_) {
      if (mounted)
        setState(
          () => _message = 'Envoi impossible ou IA indisponible. Réessayez ou revenez à l’appel manuel.',
        );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.enrolement ? 'Enrôlement facial' : 'Photo de la salle',
      ),
    ),
    body: SafeArea(
      child: Column(
        children: [
          if (widget.enrolement)
            CheckboxListTile(
              value: _consent,
              onChanged: _sending
                  ? null
                  : (v) => setState(() {
                      _consent = v ?? false;
                      if (!_consent) _photos.clear();
                    }),
              title: const Text('Consentement écrit de l’étudiant obtenu'),
            ),
          Expanded(
            child: (!widget.enrolement || _consent) && !_sending
                ? F9Camera(
                    onPhoto: (p) {
                      if (_photos.length < 5) setState(() => _photos.add(p));
                    },
                  )
                : const Center(child: Text('Capture en attente')),
          ),
          Text('${_photos.length} / 5 photos'),
          SizedBox(
            height: 70,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (var i = 0; i < _photos.length; i++)
                  InkWell(
                    onTap: _sending
                        ? null
                        : () => setState(() => _photos.removeAt(i)),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Image.memory(
                        _photos[i],
                        width: 65,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_message != null)
            Padding(padding: const EdgeInsets.all(12), child: Text(_message!)),
          FilledButton(
            onPressed:
                _sending || _photos.isEmpty || (widget.enrolement && !_consent)
                ? null
                : _send,
            child: Text(_sending ? 'Envoi…' : 'Envoyer les photos'),
          ),
          TextButton(
            onPressed: _sending ? null : () => Navigator.of(context).pop(),
            child: const Text('Retour'),
          ),
        ],
      ),
    ),
  );
}
