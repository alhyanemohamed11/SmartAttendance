import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/features/admin/application/gestion_validators.dart';

void main() {
  group('validations de formulaires', () {
    test('champ obligatoire', () {
      expect(validerObligatoire(''), isNotNull);
      expect(validerObligatoire('   '), isNotNull);
      expect(validerObligatoire('Nadia'), isNull);
    });

    test('email', () {
      expect(validerEmail(''), isNotNull);
      expect(validerEmail('abc'), isNotNull);
      expect(validerEmail('a@b'), isNotNull);
      expect(validerEmail('prenom.nom@fstg.ac.ma'), isNull);
    });

    test('code : 2 à 20 caractères sans espace', () {
      expect(validerCode(''), isNotNull);
      expect(validerCode('A'), isNotNull);
      expect(validerCode('SIT 201'), isNotNull);
      expect(validerCode('A' * 21), isNotNull);
      expect(validerCode('SIT201'), isNull);
    });

    test('matricule', () {
      expect(validerMatricule(''), isNotNull);
      expect(validerMatricule('SIT 24'), isNotNull);
      expect(validerMatricule('SIT24-001'), isNull);
    });

    test('heures : entier de 1 à 300', () {
      expect(validerHeures(''), isNotNull);
      expect(validerHeures('abc'), isNotNull);
      expect(validerHeures('0'), isNotNull);
      expect(validerHeures('301'), isNotNull);
      expect(validerHeures('42'), isNull);
    });

    test('année universitaire : années consécutives', () {
      expect(validerAnnee('2026'), isNotNull);
      expect(validerAnnee('2026/2028'), isNotNull);
      expect(validerAnnee('2026/2027'), isNull);
    });

    test('année universitaire courante', () {
      expect(anneeUniversitaireCourante(DateTime(2026, 12, 12)), '2026/2027');
      expect(anneeUniversitaireCourante(DateTime(2027, 3, 1)), '2026/2027');
      expect(anneeUniversitaireCourante(DateTime(2026, 9, 1)), '2026/2027');
    });

    test('mot de passe initial facultatif, 8 caractères minimum', () {
      expect(validerMotDePasseInitial(''), isNull);
      expect(validerMotDePasseInitial('court'), isNotNull);
      expect(validerMotDePasseInitial('12345678'), isNull);
    });

    test('créneau : fin après début, 6 h maximum', () {
      final d = DateTime(2026, 12, 14, 8, 30);
      expect(validerCreneau(d, d), isNotNull);
      expect(
        validerCreneau(d, d.subtract(const Duration(minutes: 5))),
        isNotNull,
      );
      expect(validerCreneau(d, d.add(const Duration(hours: 7))), isNotNull);
      expect(validerCreneau(d, d.add(const Duration(minutes: 105))), isNull);
      expect(validerCreneau(d, d.add(const Duration(hours: 6))), isNull);
    });
  });
}
