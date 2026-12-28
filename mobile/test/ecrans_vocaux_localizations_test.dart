import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/features/prof/presentation/appel_voix_screen.dart';

void main() {
  test('accepte uniquement une réponse affirmative isolée', () {
    for (final mot in ['présent', 'PRESENTE.', 'Présente !', 'présence', ' present ']) {
      expect(reponsePresence(mot), isTrue, reason: mot);
    }
    for (final mot in ['', 'absent', 'pas présent', 'non présente', 'présentation',
        'il est présent', 'présent ?', 'Bilal', 'je ne suis pas présente']) {
      expect(reponsePresence(mot), isFalse, reason: mot);
    }
  });

  test('accepte uniquement une réponse négative isolée pour absence', () {
    for (final mot in ['absent', 'ABSENTE.', 'Absente !', 'absence', ' absent ']) {
      expect(reponseAbsence(mot), isTrue, reason: mot);
    }
    for (final mot in ['', 'présent', 'pas absent', 'non absente', 'Bilal']) {
      expect(reponseAbsence(mot), isFalse, reason: mot);
    }
  });

  testWidgets('sans liste, aucun micro ni validation', (tester) async {
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: AppelVoixScreen(seanceId: 's-1')),
    ));
    expect(find.text('Appel vocal'), findsOneWidget);
    expect(find.byIcon(Icons.mic), findsNothing);
    expect(find.text('Valider l’appel'), findsNothing);
  });
}
