import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/models/models.dart';
import 'package:smart_attendance/core/models/requests.dart';
import 'package:smart_attendance/features/admin/data/fake_gestion_repository.dart';
import 'package:smart_attendance/features/admin/data/gestion_repository.dart';

FakeGestionRepository _repo() => FakeGestionRepository(latence: Duration.zero);

Future<void> _attend(Future<Object?> f, String code) async {
  await expectLater(
    f,
    throwsA(isA<GestionException>().having((e) => e.code, 'code', code)),
  );
}

DateTime _creneau(int jours, int h, int m) {
  final d = DateTime.now().add(Duration(days: jours));
  return DateTime(d.year, d.month, d.day, h, m);
}

void main() {
  test('suppression explicite et dépendances', () async {
    final r = _repo();
    final g = await r.creerGroupe(
      const GroupeCreate(
        code: 'TEST-G',
        libelle: 'Groupe test',
        filiereId: 'sit',
        anneeUniversitaire: '2026/2027',
      ),
    );
    final m = await r.creerModule(
      const ModuleCreate(
        code: 'TEST-M',
        libelle: 'Module test',
        filiereId: 'sit',
        heures: 12,
      ),
    );
    final a = await r.creerAffectation(
      AffectationCreate(professeurId: 'p1', moduleId: m.id, groupeId: g.id),
    );
    await _attend(r.supprimerGroupe(g.id), 'ressource_referencee');
    await _attend(r.supprimerModule(m.id), 'ressource_referencee');
    await r.supprimerAffectation(a.id);
    await r.supprimerModule(m.id);
    await r.supprimerGroupe(g.id);
    await _attend(r.supprimerSeance('s1'), 'seance_deja_validee');
    await r.supprimerSeance('s1', confirmerValidee: true);
    expect((await r.seances()).any((s) => s.id == 's1'), false);
    expect((await r.groupes()).any((x) => x.id == g.id), false);
    expect((await r.modules()).any((x) => x.id == m.id), false);
    expect((await r.affectations()).any((x) => x.id == a.id), false);
  });
  group('référentiel', () {
    test('une filière créée apparaît dans la liste', () async {
      final r = _repo();
      final f = await r.creerFiliere(
        const FiliereCreate(code: 'CYB', libelle: 'Cybersécurité'),
      );
      expect((await r.filieres()).map((x) => x.id), contains(f.id));
    });

    test('code de filière déjà utilisé : code_existant', () async {
      final r = _repo();
      await _attend(
        r.creerFiliere(const FiliereCreate(code: 'sit', libelle: 'Autre')),
        'code_existant',
      );
    });

    test('un groupe exige une filière existante', () async {
      final r = _repo();
      await _attend(
        r.creerGroupe(
          const GroupeCreate(
            code: 'X1',
            libelle: 'X1',
            filiereId: 'inconnue',
            anneeUniversitaire: '2026/2027',
          ),
        ),
        'introuvable',
      );
      final g = await r.creerGroupe(
        const GroupeCreate(
          code: 'SIT3-G1',
          libelle: 'SIT3 – G1',
          filiereId: 'sit',
          anneeUniversitaire: '2026/2027',
        ),
      );
      expect(g.filiere, 'Sécurité IT');
      expect(
        await r.groupes(),
        contains(isA<Groupe>().having((x) => x.id, 'id', g.id)),
      );
    });

    test('module : création puis doublon de code', () async {
      final r = _repo();
      final m = await r.creerModule(
        const ModuleCreate(
          code: 'SIT206',
          libelle: 'Forensique',
          filiereId: 'sit',
          heures: 30,
        ),
      );
      expect(m.heures, 30);
      await _attend(
        r.creerModule(
          const ModuleCreate(
            code: 'sit206',
            libelle: 'Doublon',
            filiereId: 'sit',
            heures: 10,
          ),
        ),
        'code_existant',
      );
    });

    test('affectation : doublon refusé', () async {
      final r = _repo();
      await r.creerAffectation(
        const AffectationCreate(
          professeurId: 'p2',
          moduleId: 'sit201',
          groupeId: 'sit2-g2',
        ),
      );
      await _attend(
        r.creerAffectation(
          const AffectationCreate(
            professeurId: 'p2',
            moduleId: 'sit201',
            groupeId: 'sit2-g2',
          ),
        ),
        'affectation_existante',
      );
    });
  });

  group('séances', () {
    SeanceCreate demande({
      required DateTime debut,
      required DateTime fin,
      String prof = 'p1',
      String groupe = 'sit2-g1',
      String module = 'sit201',
    }) => SeanceCreate(
      moduleId: module,
      groupeId: groupe,
      professeurId: prof,
      salle: 'Salle B12',
      debut: debut,
      fin: fin,
    );

    test('création valide', () async {
      final r = _repo();
      final s = await r.creerSeance(
        demande(debut: _creneau(30, 10, 0), fin: _creneau(30, 11, 45)),
      );
      expect(s.professeur, contains('Benjelloun'));
      expect(s.validee, isFalse);
      expect((await r.seances()).map((x) => x.id), contains(s.id));
    });

    test('sans affectation : affectation_inexistante', () async {
      final r = _repo();
      await _attend(
        r.creerSeance(
          demande(
            debut: _creneau(30, 10, 0),
            fin: _creneau(30, 11, 45),
            prof: 'p4',
          ),
        ),
        'affectation_inexistante',
      );
    });

    test('chevauchement : conflit_horaire', () async {
      final r = _repo();
      await r.creerSeance(
        demande(debut: _creneau(31, 10, 0), fin: _creneau(31, 11, 45)),
      );
      await _attend(
        r.creerSeance(
          demande(debut: _creneau(31, 11, 0), fin: _creneau(31, 12, 30)),
        ),
        'conflit_horaire',
      );
    });

    test('fin avant début et durée > 6 h : validation_echouee', () async {
      final r = _repo();
      await _attend(
        r.creerSeance(
          demande(debut: _creneau(32, 10, 0), fin: _creneau(32, 9, 0)),
        ),
        'validation_echouee',
      );
      await _attend(
        r.creerSeance(
          demande(debut: _creneau(32, 8, 0), fin: _creneau(32, 15, 0)),
        ),
        'validation_echouee',
      );
    });

    test(
      'suppression : séance non validée supprimée, séance validée refusée',
      () async {
        final r = _repo();
        final s = await r.creerSeance(
          demande(debut: _creneau(33, 10, 0), fin: _creneau(33, 11, 45)),
        );
        await r.supprimerSeance(s.id);
        expect((await r.seances()).map((x) => x.id), isNot(contains(s.id)));
        await _attend(r.supprimerSeance('s1'), 'seance_deja_validee');
        await _attend(r.supprimerSeance('inexistante'), 'introuvable');
      },
    );
  });

  group('comptes', () {
    test('étudiant : matricule et groupe, doublons refusés', () async {
      final r = _repo();
      const demande = UtilisateurCreate(
        email: 'Sara.Test@fstg.ac.ma',
        prenom: 'Sara',
        nom: 'Test',
        role: Role.etudiant,
        matricule: 'sit24-900',
        groupeId: 'sit2-g1',
      );
      final res = await r.creerUtilisateur(demande);
      expect(res.utilisateur.email, 'sara.test@fstg.ac.ma');
      expect(res.utilisateur.matricule, 'SIT24-900');
      expect(res.utilisateur.detail, 'SIT2 – G1 · SIT24-900');
      expect(res.motDePasseTemporaire, isNotNull);

      await _attend(r.creerUtilisateur(demande), 'email_existant');
      await _attend(
        r.creerUtilisateur(
          const UtilisateurCreate(
            email: 'autre@fstg.ac.ma',
            prenom: 'A',
            nom: 'B',
            role: Role.etudiant,
            matricule: 'SIT24-900',
            groupeId: 'sit2-g1',
          ),
        ),
        'matricule_existant',
      );
    });

    test('étudiant sans matricule : validation_echouee', () async {
      final r = _repo();
      await _attend(
        r.creerUtilisateur(
          const UtilisateurCreate(
            email: 'x@fstg.ac.ma',
            prenom: 'X',
            nom: 'Y',
            role: Role.etudiant,
            groupeId: 'sit2-g1',
          ),
        ),
        'validation_echouee',
      );
    });

    test(
      'mot de passe fourni : aucun mot de passe temporaire renvoyé',
      () async {
        final r = _repo();
        final res = await r.creerUtilisateur(
          const UtilisateurCreate(
            email: 'prof.nouveau@fstg.ac.ma',
            prenom: 'Prof',
            nom: 'Nouveau',
            role: Role.professeur,
            departement: 'Département Réseaux',
            motDePasseInitial: 'motdepasse1',
          ),
        );
        expect(res.motDePasseTemporaire, isNull);
        expect(res.utilisateur.detail, 'Département Réseaux');
        expect(
          (await r.professeurs()).map((p) => p.email),
          contains('prof.nouveau@fstg.ac.ma'),
        );
      },
    );
  });
}
