import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/audio/enregistreur_vocal.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../application/admin_providers.dart';

class EnrolementVoixScreen extends ConsumerStatefulWidget {
  const EnrolementVoixScreen({super.key, required this.etudiantId});

  final String etudiantId;

  @override
  ConsumerState<EnrolementVoixScreen> createState() => _EtatVoix();
}

class _EtatVoix extends ConsumerState<EnrolementVoixScreen> {
  final _audios = <Uint8List>[];
  bool _consentement = false;
  bool _envoi = false;
  String? _message;

  Future<void> _envoyer() async {
    setState(() {
      _envoi = true;
      _message = null;
    });
    try {
      final form = FormData();
      form.fields.add(MapEntry('etudiant_id', widget.etudiantId));
      form.fields.add(const MapEntry('consentement', 'true'));
      for (var i = 0; i < _audios.length; i++) {
        form.files.add(MapEntry(
          'audios',
          MultipartFile.fromBytes(
            _audios[i],
            filename: 'voix_$i.m4a',
            contentType: DioMediaType('audio', 'mp4'),
          ),
        ));
      }
      final r = await ref
          .read(apiClientProvider)
          .postMultipart('/api/enrolement/voix', formData: form);
      if (!mounted) return;
      if (r is Map &&
          r['etudiant_id'] == widget.etudiantId &&
          r['modalite'] == 'voix' &&
          r['enrole'] == true) {
        _audios.clear();
        ref.invalidate(etudiantsProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Voix enregistrée ✓')),
        );
        Navigator.of(context).pop();
      } else {
        _message = 'Enrôlement non confirmé. Réessayez.';
      }
    } on ApiException catch (e) {
      _message = e.message;
    } catch (_) {
      _message = 'Envoi impossible. Vérifiez la connexion.';
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Enrôlement vocal')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          CheckboxListTile(
            value: _consentement,
            title: const Text('Consentement écrit de l’étudiant obtenu'),
            onChanged: _envoi
                ? null
                : (v) => setState(() {
                      _consentement = v ?? false;
                      if (!_consentement) _audios.clear();
                    }),
          ),
          const Text(
            'Enregistrez 3 à 5 phrases d’au moins 3 secondes, dont : '
            '« Présent, je m’appelle…, groupe… ».',
          ),
          const SizedBox(height: 20),
          if (_consentement && !_envoi && _audios.length < 5)
            EnregistreurVocal(
              onAudio: (a) => setState(() => _audios.add(a)),
            ),
          const SizedBox(height: 12),
          Text('${_audios.length} / 5 enregistrements'),
          TextButton(
            onPressed: _envoi || _audios.isEmpty
                ? null
                : () => setState(_audios.removeLast),
            child: const Text('Supprimer le dernier'),
          ),
          if (_message != null) Text(_message!),
          FilledButton(
            onPressed: _envoi || !_consentement || _audios.length < 3
                ? null
                : _envoyer,
            child: Text(_envoi ? 'Envoi…' : 'Envoyer'),
          ),
        ],
      ),
    );
  }
}
