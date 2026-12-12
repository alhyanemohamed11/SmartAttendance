import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/mock/mock_data.dart';
import 'package:smart_attendance/core/models/api_models.dart';
import 'package:smart_attendance/core/models/models.dart';
import 'package:smart_attendance/core/models/requests.dart';
import 'package:smart_attendance/core/network/api_exception.dart';
import 'package:smart_attendance/features/admin/application/admin_providers.dart';
import 'package:smart_attendance/features/admin/data/admin_repository.dart';
import 'package:smart_attendance/features/etudiant/application/etudiant_providers.dart';
import 'package:smart_attendance/features/etudiant/data/etudiant_repository.dart';
import 'package:smart_attendance/features/prof/application/prof_providers.dart';
import 'package:smart_attendance/features/prof/data/prof_repository.dart';

Future<void> _attendCode(Future<Object?> f, String code) => expectLater(
  f,
  throwsA(isA<ApiException>().having((e) => e.code, 'code', code)),
);

/// Appel complet : tous les étudiants du groupe, avec le même statut.
ValiderRequest _validation(
  String seanceId,
  PresenceStatus statut, {
  AppelMode mode = AppelMode.manuel,
}) {
  return ValiderRequest(
    seanceId: seanceId,
    mode: mode,
    statuts: [
      for (final e in MockData.etudiants)
        StatutAppel(etudiantId: e.id, statut: statut),
    ],
  );
}

void main() {
  // =========================================================== Professeur
  group('FakeProfRepository', () {
    FakeProfRepository repo() => FakeProfRepository(latence: Duration.zero);

    test(
      'la liste d\u2019appel contient tout le groupe, absent par défaut',
      () async {
        final appel = await repo().appel('s2');

        expect(appel.etudiants, hasLength(MockData.etudiants.length));
        expect(
          appel.etudiants.every((e) => e.statut == PresenceStatus.absent),
          isTrue,
        );
      },
    );

    test(
      'le brouillon enregistré est relu dans la liste d\u2019appel',
      () async {
        final r = repo();
        await r.enregistrerBrouillon(
          's2',
          const BrouillonAppel(
            mode: AppelMode.visage,
            statuts: [
              StatutAppel(etudiantId: 'e1', statut: PresenceStatus.present),
            ],
          ),
        );

        final appel = await r.appel('s2');

        expect(appel.mode, AppelMode.visage);
        expect(
          appel.etudiants.firstWhere((e) => e.etudiant.id == 'e1').statut,
          PresenceStatus.present,
        );
      },
    );

    test('valider un appel complet clôt la séance', () async {
      final r = repo();

      final res = await r.validerAppel(
        _validation('s2', PresenceStatus.present),
      );

      expect(res.presents, MockData.etudiants.length);
      expect(res.absents, 0);
      expect((await r.seanceParId('s2')).validee, isTrue);
      expect((await r.historique()).map((s) => s.id), contains('s2'));
    });

    test('valider deux fois : seance_deja_validee', () async {
      final r = repo();
      await r.validerAppel(_validation('s2', PresenceStatus.present));

      await _attendCode(
        r.validerAppel(_validation('s2', PresenceStatus.present)),
        'seance_deja_validee',
      );
    });

    test('un statut « à vérifier » est refusé : statut_non_final', () async {
      await _attendCode(
        repo().validerAppel(_validation('s2', PresenceStatus.aVerifier)),
        'statut_non_final',
      );
    });

    test('un appel incomplet est refusé : appel_incomplet', () async {
      await _attendCode(
        repo().validerAppel(
          const ValiderRequest(
            seanceId: 's2',
            mode: AppelMode.manuel,
            statuts: [
              StatutAppel(etudiantId: 'e1', statut: PresenceStatus.present),
            ],
          ),
        ),
        'appel_incomplet',
      );
    });

    test('un étudiant inconnu est refusé : etudiant_hors_groupe', () async {
      await _attendCode(
        repo().validerAppel(
          const ValiderRequest(
            seanceId: 's2',
            mode: AppelMode.manuel,
            statuts: [
              StatutAppel(
                etudiantId: 'inconnu',
                statut: PresenceStatus.present,
              ),
            ],
          ),
        ),
        'etudiant_hors_groupe',
      );
    });

    test('séance inexistante : introuvable', () async {
      await _attendCode(repo().seanceParId('nope'), 'introuvable');
    });
  });

  // ============================================================ Étudiant
  group('FakeEtudiantRepository', () {
    FakeEtudiantRepository repo() =>
        FakeEtudiantRepository(latence: Duration.zero);

    test('une réclamation passe l\u2019absence à « en réclamation »', () async {
      final r = repo();

      final rec = await r.deposerReclamation(
        const ReclamationCreate(
          absenceId: 'ab1',
          motifCode: 'maladie',
          description: 'Certificat joint.',
        ),
      );

      expect(rec.motif, 'Maladie');
      final absence = (await r.mesAbsences()).firstWhere((a) => a.id == 'ab1');
      expect(absence.statut, AbsenceStatut.enReclamation);
      expect(await r.mesReclamations(), hasLength(1));
    });

    test(
      'une seule réclamation par absence : absence_non_reclamable',
      () async {
        final r = repo();
        const requete = ReclamationCreate(
          absenceId: 'ab1',
          motifCode: 'autre',
          description: 'x',
        );
        await r.deposerReclamation(requete);

        await _attendCode(
          r.deposerReclamation(requete),
          'absence_non_reclamable',
        );
      },
    );

    test('une absence justifiée ne se réclame pas', () async {
      await _attendCode(
        repo().deposerReclamation(
          const ReclamationCreate(
            absenceId: 'ab3',
            motifCode: 'autre',
            description: 'x',
          ),
        ),
        'absence_non_reclamable',
      );
    });

    test('absence inconnue : introuvable', () async {
      await _attendCode(
        repo().deposerReclamation(
          const ReclamationCreate(
            absenceId: 'zz',
            motifCode: 'autre',
            description: 'x',
          ),
        ),
        'introuvable',
      );
    });

    test(
      'marquer lues les notifications met à jour le compteur de l\u2019accueil',
      () async {
        final r = repo();
        expect((await r.accueil()).nonLues, greaterThan(0));

        await r.toutMarquerLu();

        expect((await r.accueil()).nonLues, 0);
        expect(await r.mesNotifications(nonLuesSeulement: true), isEmpty);
      },
    );

    test('marquerLue ne touche qu\u2019une notification', () async {
      final r = repo();
      final avant = (await r.mesNotifications(nonLuesSeulement: true)).length;

      await r.marquerLue('n1');

      expect(
        (await r.mesNotifications(nonLuesSeulement: true)).length,
        avant - 1,
      );
    });
  });

  // ======================================================= Administrateur
  group('FakeAdminRepository', () {
    FakeAdminRepository repo() => FakeAdminRepository(latence: Duration.zero);

    test('traiter une réclamation en attente la met à jour', () async {
      final r = repo();

      final t = await r.traiterReclamation(
        'r1',
        const TraiterRequest(
          decision: ReclamationStatut.acceptee,
          reponse: 'OK',
        ),
      );

      expect(t.statut, ReclamationStatut.acceptee);
      expect(t.reponse, 'OK');
      final enAttente = await r.listeReclamations(
        statut: ReclamationStatut.enAttente,
      );
      expect(enAttente.map((x) => x.id), isNot(contains('r1')));
    });

    test('traiter deux fois : reclamation_deja_traitee', () async {
      final r = repo();
      const requete = TraiterRequest(decision: ReclamationStatut.refusee);
      await r.traiterReclamation('r1', requete);

      await _attendCode(
        r.traiterReclamation('r1', requete),
        'reclamation_deja_traitee',
      );
    });

    test('le tableau de bord compte les réclamations en attente', () async {
      final r = repo();
      final avant = (await r.dashboard()).reclamationsEnAttente;

      await r.traiterReclamation(
        'r1',
        const TraiterRequest(decision: ReclamationStatut.acceptee),
      );

      expect((await r.dashboard()).reclamationsEnAttente, avant - 1);
    });

    test('comptes filtrés par rôle', () async {
      final profs = await repo().comptes(role: Role.professeur);

      expect(profs, isNotEmpty);
      expect(profs.every((u) => u.role == Role.professeur), isTrue);
    });

    test('paramètres : enregistrement valide puis relecture', () async {
      final r = repo();

      await r.enregistrerParametres(const Parametres(seuilAbsences: 5));

      expect((await r.parametres()).seuilAbsences, 5);
    });

    test('paramètres incohérents refusés : validation_echouee', () async {
      await _attendCode(
        repo().enregistrerParametres(
          const Parametres(seuilBas: 1.2, seuilHaut: 1.0),
        ),
        'validation_echouee',
      );
    });
  });

  // ================================================================ Modèle
  group('Parametres', () {
    test('les valeurs par défaut respectent le contrat', () {
      expect(const Parametres().erreur, isNull);
    });

    test('contraintes du contrat', () {
      expect(const Parametres(seuilBas: 0.4).erreur, isNotNull);
      expect(const Parametres(seuilHaut: 1.6).erreur, isNotNull);
      expect(const Parametres(voixSeuilVerifier: 0.8).erreur, isNotNull);
      expect(
        const Parametres(poidsVisage: 0.7, poidsVoix: 0.4).erreur,
        isNotNull,
      );
    });

    test('toJson / fromJson sont symétriques', () {
      const p = Parametres(seuilBas: 0.85, seuilHaut: 1.05, seuilAbsences: 6);
      final copie = Parametres.fromJson(p.toJson());

      expect(copie.seuilBas, 0.85);
      expect(copie.seuilHaut, 1.05);
      expect(copie.seuilAbsences, 6);
    });
  });

  // ================================================================ Providers
  group('providers (USE_MOCK par défaut)', () {
    test('les repositories factices sont utilisés sans configuration', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);

      expect(c.read(profRepositoryProvider), isA<FakeProfRepository>());
      expect(c.read(etudiantRepositoryProvider), isA<FakeEtudiantRepository>());
      expect(c.read(adminRepositoryProvider), isA<FakeAdminRepository>());
    });

    test('les providers asynchrones lisent le repository', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);

      expect(
        await c.read(accueilEtudiantProvider.future),
        isA<AccueilEtudiant>(),
      );
      expect(await c.read(parametresProvider.future), isA<Parametres>());
      expect((await c.read(appelProvider('s2').future)).etudiants, isNotEmpty);
      expect((await c.read(seanceProvider('s2').future)).id, 's2');
    });
  });
}
