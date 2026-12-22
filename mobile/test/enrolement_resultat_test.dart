import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/models/api_models.dart';

/// `EnrolementOut` de CONTRAT_API.md §5.1 : le statut d'enrôlement n'est
/// actualisé dans Flutter que si la réponse confirme cet étudiant.
void main() {
  const ok = <String, dynamic>{
    'etudiant_id': 'e22',
    'modalite': 'visage',
    'enrole': true,
    'nb_echantillons': 3,
    'qualite': null,
  };

  test('lecture de EnrolementOut', () {
    final r = EnrolementResultat.fromJson(ok);
    expect(r.etudiantId, 'e22');
    expect(r.modalite, 'visage');
    expect(r.enrole, isTrue);
    expect(r.nbEchantillons, 3);
  });

  test('confirmé seulement pour le bon étudiant, en visage, enrôlé', () {
    expect(EnrolementResultat.fromJson(ok).confirmePour('e22'), isTrue);
    expect(EnrolementResultat.fromJson(ok).confirmePour('e23'), isFalse);
    expect(
      EnrolementResultat.fromJson({...ok, 'enrole': false}).confirmePour('e22'),
      isFalse,
    );
    expect(
      EnrolementResultat.fromJson({...ok, 'modalite': 'voix'}).confirmePour('e22'),
      isFalse,
    );
  });

  test('réponse incomplète : jamais confirmée', () {
    expect(EnrolementResultat.fromJson(const {}).confirmePour('e22'), isFalse);
    expect(
      EnrolementResultat.fromJson(const {'etudiant_id': 'e22'}).confirmePour('e22'),
      isFalse,
    );
  });
}
