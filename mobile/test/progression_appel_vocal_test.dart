import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/features/prof/application/progression_appel_vocal.dart';

void main() {
  const progression = ProgressionAppelVocal();
  const ids = ['attendu', 'suivant', 'autre'];

  test('un résultat tardif reste lié à son attendu capturé', () {
    expect(
      progression.reponse(
        courant: 1,
        attenduCapture: ids[0],
        etudiantReconnu: ids[0],
        ids: ids,
      ),
      isNull,
    );
  });

  test('la reconnaissance nette d’un autre étudiant ne fait pas avancer', () {
    expect(
      progression.reponse(
        courant: 0,
        attenduCapture: ids[0],
        etudiantReconnu: ids[2],
        ids: ids,
      ),
      isNull,
    );
  });

  test('seul l’attendu reconnu avance ; Passer avance explicitement', () {
    expect(
      progression.reponse(
        courant: 0,
        attenduCapture: ids[0],
        etudiantReconnu: ids[0],
        ids: ids,
      ),
      1,
    );
    expect(progression.passer(courant: 0, ids: ids, dejaTranches: {ids[1]}), 2);
  });
}
