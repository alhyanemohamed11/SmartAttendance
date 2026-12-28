import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/audio/segmentateur_vocal.dart';

Uint8List trame(int amplitude) {
  final bytes = ByteData(640);
  for (var i = 0; i < 320; i++) {
    bytes.setInt16(i * 2, amplitude, Endian.little);
  }
  return bytes.buffer.asUint8List();
}

void main() {
  test('appel automatique : 400 ms de parole minimum par tour', () {
    for (final duree in [19, 20, 30]) {
      var nombre = 0;
      final micro = SegmentateurVocal(
        minimumTrames: 20,
        contexteCapture: () => const ContexteSegmentVocal(
          etudiantAttenduId: 'bilal', etudiantsDejaReconnus: [],
        ),
        onSegment: (_, contexte) {
          expect(contexte.etudiantAttenduId, 'bilal');
          nombre++;
        },
      );
      for (var i = 0; i < duree; i++) {
        micro.ajouter(trame(1200));
      }
      micro.terminer();
      expect(nombre, duree >= 20 ? 1 : 0);
    }
  });

  test('produit un WAV mono 16 kHz après 1,5 s de parole et un silence', () {
    final segments = <(Uint8List, ContexteSegmentVocal)>[];
    final decoupeur = SegmentateurVocal(
      contexteCapture: () => const ContexteSegmentVocal(
        etudiantAttenduId: 'e1',
        etudiantsDejaReconnus: [],
      ),
      onSegment: (wav, contexte) => segments.add((wav, contexte)),
    );
    for (var i = 0; i < 90; i++) {
      decoupeur.ajouter(trame(1200));
    }
    for (var i = 0; i < 35; i++) {
      decoupeur.ajouter(trame(0));
    }

    expect(segments, hasLength(1));
    final wavAudio = segments.single.$1;
    final wav = ByteData.sublistView(wavAudio);
    expect(String.fromCharCodes(wavAudio.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(wavAudio.sublist(8, 12)), 'WAVE');
    expect(wav.getUint32(24, Endian.little), 16000);
    expect(wav.getUint16(22, Endian.little), 1);
    expect(wav.getUint16(34, Endian.little), 16);
    expect(segments.single.$2.etudiantAttenduId, 'e1');
  });

  test('ignore le bruit faible et borne chaque segment à 30 secondes', () {
    final segments = <Uint8List>[];
    final decoupeur = SegmentateurVocal(
      contexteCapture: () => const ContexteSegmentVocal(
        etudiantAttenduId: 'e1',
        etudiantsDejaReconnus: [],
      ),
      onSegment: (wav, _) => segments.add(wav),
    );
    for (var i = 0; i < 100; i++) {
      decoupeur.ajouter(trame(100));
    }
    for (var i = 0; i < 1600; i++) {
      decoupeur.ajouter(trame(1200));
    }
    expect(segments, hasLength(1));
    expect(segments.single.length, lessThanOrEqualTo(44 + 16000 * 2 * 30));
    decoupeur.terminer();
    expect(segments, hasLength(2));
  });

  test('fige l’étudiant attendu au début du segment, pas à sa fin', () {
    var attendu = 'e1';
    final segments = <(Uint8List, ContexteSegmentVocal)>[];
    final decoupeur = SegmentateurVocal(
      contexteCapture: () => ContexteSegmentVocal(
        etudiantAttenduId: attendu,
        etudiantsDejaReconnus: const [],
      ),
      onSegment: (wav, contexte) => segments.add((wav, contexte)),
    );
    for (var i = 0; i < 80; i++) {
      decoupeur.ajouter(trame(1200));
    }
    attendu = 'e2';
    for (var i = 0; i < 35; i++) {
      decoupeur.ajouter(trame(0));
    }

    expect(segments.single.$2.etudiantAttenduId, 'e1');
  });

  test('ignore une courte voix de consigne et les blocs de bruit faible', () {
    final segments = <Uint8List>[];
    final decoupeur = SegmentateurVocal(
      contexteCapture: () => const ContexteSegmentVocal(
        etudiantAttenduId: 'e1',
        etudiantsDejaReconnus: [],
      ),
      onSegment: (wav, _) => segments.add(wav),
    );
    for (var i = 0; i < 45; i++) {
      decoupeur.ajouter(trame(1200)); // 900 ms de parole.
    }
    for (var i = 0; i < 35; i++) {
      decoupeur.ajouter(trame(0));
    }
    for (var i = 0; i < 100; i++) {
      decoupeur.ajouter(trame(100));
    }

    expect(segments, isEmpty);
  });
}
