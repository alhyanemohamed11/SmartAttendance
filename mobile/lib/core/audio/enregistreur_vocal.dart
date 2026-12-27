import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class EnregistreurVocal extends StatefulWidget {
  const EnregistreurVocal({super.key, required this.onAudio});

  final ValueChanged<Uint8List> onAudio;

  @override
  State<EnregistreurVocal> createState() => _EnregistreurVocalState();
}

class _EnregistreurVocalState extends State<EnregistreurVocal> {
  final _micro = AudioRecorder();
  bool _enCours = false;
  bool _occupe = false;

  Future<void> _basculer() async {
    setState(() => _occupe = true);
    try {
      if (_enCours) {
        final chemin = await _micro.stop();
        _enCours = false;
        if (chemin != null) {
          final fichier = File(chemin);
          final octets = await fichier.readAsBytes();
          await fichier.delete();
          if (mounted) widget.onAudio(octets);
        }
      } else if (await _micro.hasPermission()) {
        final dossier = await getTemporaryDirectory();
        await _micro.start(
          const RecordConfig(encoder: AudioEncoder.aacLc, numChannels: 1),
          path: '${dossier.path}/voix.m4a',
        );
        _enCours = true;
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Autorisez le micro.')),
        );
      }
    } finally {
      if (mounted) setState(() => _occupe = false);
    }
  }

  @override
  void dispose() {
    _micro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: _occupe ? null : _basculer,
      icon: Icon(_enCours ? Icons.stop : Icons.mic),
      label: Text(_enCours ? 'Arrêter' : 'Enregistrer'),
    );
  }
}
