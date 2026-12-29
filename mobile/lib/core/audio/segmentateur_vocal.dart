import 'dart:math' as math;
import 'dart:typed_data';

/// Découpe le flux PCM mono 16 kHz en phrases séparées par 700 ms de silence.
/// Les blocs et le WAV restent uniquement en mémoire.
class ContexteSegmentVocal {
  const ContexteSegmentVocal({
    required this.etudiantAttenduId,
    required this.etudiantsDejaReconnus,
  });

  final String? etudiantAttenduId;
  final List<String> etudiantsDejaReconnus;
}

class SegmentateurVocal {
  SegmentateurVocal({
    required this.onSegment,
    required this.contexteCapture,
    this.minimumTrames = 75,
    this.silenceFin = 35,
  });

  static const int frequence = 16000;
  static const int _octetsParTrame = 640; // 20 ms, PCM16 mono.
  final int silenceFin; // Trames de silence pour clore un segment (35 = 700 ms).
  static const int _preRoll = 15; // 300 ms.
  static const int _dureeMaxTrames = 1500; // 30 s.
  final int minimumTrames; // Une trame représente 20 ms.
  static const double _seuilRms = 220;

  final void Function(Uint8List wav, ContexteSegmentVocal contexte) onSegment;
  final ContexteSegmentVocal Function() contexteCapture;
  final List<int> _pending = [];
  final List<Uint8List> _preRollFrames = [];
  final List<Uint8List> _segmentFrames = [];
  bool _actif = false;
  int _silence = 0;
  int _voix = 0;
  ContexteSegmentVocal? _contexte;

  void ajouter(Uint8List bloc) {
    _pending.addAll(bloc);
    while (_pending.length >= _octetsParTrame) {
      final frame = Uint8List.fromList(_pending.sublist(0, _octetsParTrame));
      _pending.removeRange(0, _octetsParTrame);
      _traiter(frame);
    }
  }

  void terminer() {
    if (_pending.length >= 2) {
      final frame = Uint8List(_octetsParTrame);
      frame.setRange(0, _pending.length, _pending);
      _traiter(frame);
    }
    _emettre();
    _pending.clear();
    _preRollFrames.clear();
  }

  void _traiter(Uint8List frame) {
    var somme = 0.0;
    final data = ByteData.sublistView(frame);
    for (var i = 0; i < frame.lengthInBytes; i += 2) {
      final n = data.getInt16(i, Endian.little);
      somme += n * n;
    }
    final rms = math.sqrt(somme / (frame.lengthInBytes / 2));
    final voix = rms >= _seuilRms;

    if (!_actif) {
      _preRollFrames.add(frame);
      if (_preRollFrames.length > _preRoll) _preRollFrames.removeAt(0);
      if (!voix) return;
      _actif = true;
      _contexte = contexteCapture();
      _segmentFrames.addAll(_preRollFrames);
      _voix = 1;
      _silence = 0;
    } else {
      _segmentFrames.add(frame);
      if (voix) {
        _voix++;
        _silence = 0;
      } else {
        _silence++;
      }
    }

    if (_silence >= silenceFin || _segmentFrames.length >= _dureeMaxTrames) {
      _emettre();
    }
  }

  void _emettre() {
    final contexte = _contexte;
    if (_actif &&
        _voix >= minimumTrames &&
        _segmentFrames.isNotEmpty &&
        contexte != null) {
      final pcm = BytesBuilder(copy: false);
      for (final frame in _segmentFrames) {
        pcm.add(frame);
      }
      onSegment(_wav(pcm.takeBytes()), contexte);
    }
    _segmentFrames.clear();
    _actif = false;
    _silence = 0;
    _voix = 0;
    _contexte = null;
  }

  static Uint8List _wav(Uint8List pcm) {
    final out = ByteData(44 + pcm.lengthInBytes);
    void putText(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        out.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    putText(0, 'RIFF');
    out.setUint32(4, 36 + pcm.lengthInBytes, Endian.little);
    putText(8, 'WAVE');
    putText(12, 'fmt ');
    out.setUint32(16, 16, Endian.little);
    out.setUint16(20, 1, Endian.little);
    out.setUint16(22, 1, Endian.little);
    out.setUint32(24, frequence, Endian.little);
    out.setUint32(28, frequence * 2, Endian.little);
    out.setUint16(32, 2, Endian.little);
    out.setUint16(34, 16, Endian.little);
    putText(36, 'data');
    out.setUint32(40, pcm.lengthInBytes, Endian.little);
    final wav = Uint8List(44 + pcm.lengthInBytes);
    wav.setRange(0, 44, out.buffer.asUint8List(0, 44));
    wav.setRange(44, wav.length, pcm);
    return wav;
  }
}
