import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/api_models.dart';
import '../network/api_exception.dart';
import '../providers.dart';
import 'f9_camera.dart';

class F9CaptureScreen extends ConsumerStatefulWidget {
  const F9CaptureScreen({
    super.key,
    required this.id,
    required this.enrolement,
    this.onEnrolementReussi,
  });
  final String id;
  final bool enrolement;

  /// Appelé uniquement quand le backend a confirmé l'enrôlement facial
  /// (réponse 200 dont l'identifiant et le statut `enrole` correspondent).
  final ValueChanged<EnrolementResultat>? onEnrolementReussi;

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
      final reponse = await envoyerPhotosF9(
        ref.read(apiClientProvider),
        widget.id,
        _photos,
        enrolement: widget.enrolement,
      );
      if (!mounted) return;
      if (!widget.enrolement) {
        setState(() {
          _photos.clear();
          _message = 'Réponse reçue. Service IA non validé : aucun résultat de présence confirmé par cet écran.';
        });
        return;
      }
      final resultat = reponse is Map
          ? EnrolementResultat.fromJson(Map<String, dynamic>.from(reponse))
          : null;
      if (resultat == null || !resultat.confirmePour(widget.id)) {
        // Statut non actualisé : on ne fait confiance qu'à une réponse conforme.
        setState(
          () => _message = 'Réponse inattendue du serveur : enrôlement non confirmé. Réessayez.',
        );
        return;
      }
      // Les photos ne restent pas en mémoire après un succès.
      setState(() => _photos.clear());
      widget.onEnrolementReussi?.call(resultat);
    } on ApiException catch (e) {
      // Photos conservées : l'administrateur peut retirer la mauvaise et réessayer.
      if (mounted) {
        setState(
          () => _message = e.isIaUnavailable
              ? 'Service IA indisponible. Réessayez plus tard ; l’appel manuel reste possible.'
              : e.message,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Envoi impossible. Vérifiez la connexion et réessayez.',
        );
      }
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
                : Center(
                    child: _sending
                        ? const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 12),
                              Text('Analyse des photos…'),
                            ],
                          )
                        : const Text('Capture en attente'),
                  ),
          ),
          Text('${_photos.length} / 5 photos · touchez une photo pour la retirer'),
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
            child: Text(
              _sending
                  ? 'Envoi…'
                  : (_message != null ? 'Réessayer' : 'Envoyer les photos'),
            ),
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
