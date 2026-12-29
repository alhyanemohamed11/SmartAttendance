import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  void _effacerAudios() {
    for (final audio in _audios) {
      audio.fillRange(0, audio.length, 0);
    }
    _audios.clear();
  }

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
        form.files.add(
          MapEntry(
            'audios',
            MultipartFile.fromBytes(
              _audios[i],
              filename: 'voix_$i.m4a',
              contentType: DioMediaType('audio', 'mp4'),
            ),
          ),
        );
      }
      final r = await ref
          .read(apiClientProvider)
          .postMultipart('/api/enrolement/voix', formData: form);
      if (!mounted) return;
      if (r is Map &&
          r['etudiant_id'] == widget.etudiantId &&
          r['modalite'] == 'voix' &&
          r['enrole'] == true) {
        ref.invalidate(etudiantsProvider);
        ref.invalidate(comptesProvider);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Voix enregistrée ✓')));
        Navigator.of(context).pop();
      } else {
        _message = 'Enrôlement non confirmé. Réessayez.';
      }
    } on ApiException catch (e) {
      _message = '${e.message} Réenregistrez les échantillons puis réessayez.';
    } catch (_) {
      _message = 'Envoi impossible. Les échantillons ont été supprimés; réenregistrez-les.';
    } finally {
      _effacerAudios();
      if (mounted) setState(() => _envoi = false);
    }
  }

  Future<void> _revoquer() async {
    final confirmer = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Révoquer l’empreinte vocale ?'),
        content: const Text(
          'La référence vocale sera supprimée. Un nouvel enrôlement sera nécessaire pour utiliser l’appel vocal.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmer != true || !mounted) return;
    setState(() {
      _envoi = true;
      _message = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .delete('/api/enrolement/voix/${widget.etudiantId}');
      ref.invalidate(etudiantsProvider);
      ref.invalidate(comptesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Empreinte vocale supprimée.')),
        );
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      _message = e.message;
    } catch (_) {
      _message =
          'Suppression impossible. Vérifiez la connexion puis réessayez.';
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  void dispose() {
    _effacerAudios();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final empreintePresente =
        ref
            .watch(etudiantsProvider)
            .asData
            ?.value
            .any(
              (etudiant) =>
                  etudiant.id == widget.etudiantId && etudiant.enroleVoix,
            ) ??
        false;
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
                    if (!_consentement) _effacerAudios();
                  }),
          ),
          const Text(
            'Enregistrez 3 à 5 phrases d’au moins 3 secondes, dont : '
            '« Présent, je m’appelle…, groupe… ».',
          ),
          const SizedBox(height: 20),
          if (_consentement && !_envoi && _audios.length < 5)
            EnregistreurVocal(
              onAudio: (a) async {
                if (!mounted) {
                  a.fillRange(0, a.length, 0);
                  return;
                }
                setState(() => _audios.add(a));
              },
            ),
          const SizedBox(height: 12),
          Text('${_audios.length} / 5 enregistrements'),
          TextButton(
            onPressed: _envoi || _audios.isEmpty
                ? null
                : () => setState(() {
                    final audio = _audios.removeLast();
                    audio.fillRange(0, audio.length, 0);
                  }),
            child: const Text('Supprimer le dernier'),
          ),
          if (_message != null) Text(_message!),
          FilledButton(
            onPressed: _envoi || !_consentement || _audios.length < 3
                ? null
                : _envoyer,
            child: Text(_envoi ? 'Envoi…' : 'Envoyer'),
          ),
          if (empreintePresente) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _envoi ? null : _revoquer,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Révoquer l’empreinte vocale'),
            ),
          ],
        ],
      ),
    );
  }
}
