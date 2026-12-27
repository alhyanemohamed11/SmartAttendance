import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class EnregistreurVocal extends StatefulWidget {
  const EnregistreurVocal({super.key, required this.onAudio});

  final Future<void> Function(Uint8List) onAudio;

  @override
  State<EnregistreurVocal> createState() => _EnregistreurVocalState();
}

class _EnregistreurVocalState extends State<EnregistreurVocal> {
  final _micro = AudioRecorder();
  bool _enCours = false;
  bool _occupe = false;
  String? _erreur;

  Future<void> _basculer() async {
    setState(() => _occupe = true);
    String? cheminTemporaire;
    try {
      _erreur = null;
      if (_enCours) {
        cheminTemporaire = await _micro.stop();
        _enCours = false;
        if (cheminTemporaire != null) {
          final fichier = File(cheminTemporaire);
          final octets = await fichier.readAsBytes();
          if (await fichier.exists()) await fichier.delete();
          cheminTemporaire = null;
          var transmis = false;
          try {
            await widget.onAudio(octets);
            transmis = true;
          } finally {
            // Le callback efface les octets après le traitement.
            if (!transmis) octets.fillRange(0, octets.length, 0);
          }
        }
      } else if (await _micro.hasPermission()) {
        final dossier = await getTemporaryDirectory();
        cheminTemporaire =
            '${dossier.path}/voix_${DateTime.now().microsecondsSinceEpoch}.m4a';
        await _micro.start(
          const RecordConfig(encoder: AudioEncoder.aacLc, numChannels: 1),
          path: cheminTemporaire,
        );
        cheminTemporaire = null;
        _enCours = true;
      } else if (mounted) {
        _erreur = 'Accès au micro refusé. Autorisez-le dans les réglages puis réessayez.';
      }
    } catch (_) {
      _enCours = false;
      _erreur = 'Enregistrement impossible. Vérifiez le micro puis réessayez.';
    } finally {
      if (cheminTemporaire != null) {
        try {
          final fichier = File(cheminTemporaire);
          if (await fichier.exists()) await fichier.delete();
        } catch (_) {
          _erreur = 'Impossible de supprimer le fichier audio temporaire.';
        }
      }
      if (mounted) setState(() => _occupe = false);
    }
  }

  @override
  void dispose() {
    unawaited(_terminerEtSupprimer());
    super.dispose();
  }

  Future<void> _terminerEtSupprimer() async {
    try {
      final chemin = await _micro.stop();
      if (chemin != null) {
        final fichier = File(chemin);
        if (await fichier.exists()) await fichier.delete();
      }
    } catch (_) {
      // Le nettoyage est tenté même si le plugin n'a plus de capture active.
    } finally {
      await _micro.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FilledButton.icon(
          onPressed: _occupe ? null : _basculer,
          icon: Icon(_enCours ? Icons.stop : Icons.mic),
          label: Text(
            _occupe
                ? 'Traitement…'
                : _enCours
                ? 'Arrêter'
                : 'Enregistrer',
          ),
        ),
        if (_erreur != null) ...[
          const SizedBox(height: 8),
          Text(
            _erreur!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }
}
