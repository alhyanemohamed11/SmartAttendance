import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/models/api_models.dart';
import 'package:smart_attendance/core/models/models.dart';
import 'package:smart_attendance/core/models/requests.dart';
import 'package:smart_attendance/core/network/api_exception.dart';
import 'package:smart_attendance/features/admin/data/api_admin_repository.dart';
import 'package:smart_attendance/features/etudiant/data/api_etudiant_repository.dart';
import 'package:smart_attendance/features/prof/data/api_prof_repository.dart';

import 'support/fake_server.dart';

// ------------------------------------------------------------------ Données

Map<String, dynamic> _seance({String id = 's1', bool validee = false}) => {
  'id': id,
  'module_id': 'sit203',
  'module': 'Programmation mobile',
  'groupe_id': 'sit2-g1',
  'groupe': 'SIT2 – G1',
  'professeur_id': 'p1',
  'professeur': 'Pr. K. Benjelloun',
  'salle': 'Salle B12',
  'debut': '2026-12-11T08:30:00Z',
  'fin': '2026-12-11T10:15:00Z',
  'effectif': 24,
  'presents': validee ? 22 : null,
  'mode': validee ? 'manuel' : null,
  'validee': validee,
};

Map<String, dynamic> _etudiant(String id, {String? statut}) => {
  'id': id,
  'prenom': 'Yasmine',
  'nom': 'El Idrissi',
  'matricule': 'SIT24-001',
  'avatar_index': 0,
  'enrole_visage': true,
  'enrole_voix': false,
  if (statut != null) 'statut': statut,
};

Map<String, dynamic> _reclamation({String statut = 'en_attente'}) => {
  'id': 'a1',
  'absence_id': 'a1',
  'etudiant': {
    'id': 'e1',
    'prenom': 'Yasmine',
    'nom': 'El Idrissi',
    'matricule': 'SIT24-001',
    'groupe': 'SIT2 – G1',
    'avatar_index': 0,
  },
  'module': 'Cryptographie',
  'date_absence': '2026-12-05T10:30:00Z',
  'motif': 'erreur_reconnaissance',
  'description': 'J\u2019étais au deuxième rang.',
  'cree_le': '2026-12-06T09:00:00Z',
  'statut': statut,
  'reponse': null,
  'justificatif': null,
  'mode': 'visage',
  'distance': 1.18,
};

Future<void> _attendCode(Future<Object?> f, String code) => expectLater(
  f,
  throwsA(isA<ApiException>().having((e) => e.code, 'code', code)),
);

void main() {
  // ===================================================== ApiProfRepository
  group('ApiProfRepository', () {
    test(
      'seancesDuJour envoie la date du jour et décode les séances',
      () async {
        final serveur = FauxServeur({
          'GET /api/seances': Reponse(200, [_seance(), _seance(id: 's2')]),
        });
        final repo = ApiProfRepository(
          clientPour(serveur),
          maintenant: () => DateTime(2026, 12, 11, 9),
        );

        final seances = await repo.seancesDuJour();

        expect(seances.map((s) => s.id), ['s1', 's2']);
        expect(serveur.derniere.queryParameters['date'], '2026-12-11');
        expect(serveur.derniere.headers['Authorization'], 'Bearer mock-token');
      },
    );

    test('historique demande les séances validées', () async {
      final serveur = FauxServeur({
        'GET /api/seances': Reponse(200, [_seance(validee: true)]),
      });
      final repo = ApiProfRepository(clientPour(serveur));

      final seances = await repo.historique();

      expect(seances.single.validee, isTrue);
      expect(seances.single.presents, 22);
      expect(serveur.derniere.queryParameters['statut'], 'validee');
    });

    test('appel décode la liste des étudiants et leur statut', () async {
      final serveur = FauxServeur({
        'GET /api/seances/s1/appel': Reponse(200, {
          'seance': _seance(),
          'mode': 'visage',
          'etudiants': [
            _etudiant('e1', statut: 'present'),
            _etudiant('e2', statut: 'absent'),
          ],
        }),
      });
      final repo = ApiProfRepository(clientPour(serveur));

      final appel = await repo.appel('s1');

      expect(appel.mode, AppelMode.visage);
      expect(appel.etudiants, hasLength(2));
      expect(appel.etudiants.first.statut, PresenceStatus.present);
    });

    test(
      'enregistrerBrouillon envoie un PUT avec le mode et les statuts',
      () async {
        final serveur = FauxServeur({
          'PUT /api/seances/s1/appel': Reponse(200, {
            'seance': _seance(),
            'mode': 'manuel',
            'etudiants': [_etudiant('e1', statut: 'present')],
          }),
        });
        final repo = ApiProfRepository(clientPour(serveur));

        await repo.enregistrerBrouillon(
          's1',
          const BrouillonAppel(
            mode: AppelMode.manuel,
            statuts: [
              StatutAppel(etudiantId: 'e1', statut: PresenceStatus.present),
            ],
          ),
        );

        final corps = serveur.derniere.data as Map<String, dynamic>;
        expect(corps['mode'], 'manuel');
        expect((corps['statuts'] as List).single['etudiant_id'], 'e1');
      },
    );

    test(
      'validerAppel envoie le corps du contrat et décode ValiderOut',
      () async {
        final serveur = FauxServeur({
          'POST /api/absences/valider': Reponse(200, {
            'seance': _seance(validee: true),
            'presents': 22,
            'absents': 2,
            'absences_creees': 2,
            'notifications_envoyees': 2,
          }),
        });
        final repo = ApiProfRepository(clientPour(serveur));

        final r = await repo.validerAppel(
          const ValiderRequest(
            seanceId: 's1',
            mode: AppelMode.manuel,
            statuts: [
              StatutAppel(
                etudiantId: 'e1',
                statut: PresenceStatus.present,
                score: 0.52,
              ),
              StatutAppel(etudiantId: 'e2', statut: PresenceStatus.absent),
            ],
          ),
        );

        expect(r.presents, 22);
        expect(r.absencesCreees, 2);
        expect(r.seance.validee, isTrue);
        final corps = serveur.derniere.data as Map<String, dynamic>;
        expect(corps['seance_id'], 's1');
        expect(corps['mode'], 'manuel');
        expect(corps['statuts'], hasLength(2));
      },
    );

    test(
      'validerAppel refuse un statut non définitif sans appeler le serveur',
      () async {
        final serveur = FauxServeur({});
        final repo = ApiProfRepository(clientPour(serveur));

        await _attendCode(
          repo.validerAppel(
            const ValiderRequest(
              seanceId: 's1',
              mode: AppelMode.visage,
              statuts: [
                StatutAppel(etudiantId: 'e1', statut: PresenceStatus.aVerifier),
              ],
            ),
          ),
          'statut_non_final',
        );
        expect(serveur.requetes, isEmpty);
      },
    );

    test(
      'une erreur {code, message} du serveur devient une ApiException',
      () async {
        final serveur = FauxServeur({
          'POST /api/absences/valider': const Reponse(409, {
            'code': 'seance_deja_validee',
            'message': 'L\u2019appel de cette séance est déjà validé.',
          }),
        });
        final repo = ApiProfRepository(clientPour(serveur));

        await expectLater(
          repo.validerAppel(
            const ValiderRequest(
              seanceId: 's1',
              mode: AppelMode.manuel,
              statuts: [
                StatutAppel(etudiantId: 'e1', statut: PresenceStatus.present),
              ],
            ),
          ),
          throwsA(
            isA<ApiException>()
                .having((e) => e.code, 'code', 'seance_deja_validee')
                .having((e) => e.statusCode, 'statusCode', 409),
          ),
        );
      },
    );

    test('une réponse inattendue devient reponse_invalide', () async {
      final serveur = FauxServeur({
        'GET /api/seances/s1': const Reponse(200, 'pas un objet'),
      });
      final repo = ApiProfRepository(clientPour(serveur));

      await _attendCode(repo.seanceParId('s1'), 'reponse_invalide');
    });

    test(
      'la reconnaissance non branchée se comporte comme une IA indisponible',
      () async {
        final repo = ApiProfRepository(clientPour(FauxServeur({})));

        await expectLater(
          repo.analyserPhotos(2),
          throwsA(
            isA<ApiException>().having(
              (e) => e.isIaUnavailable,
              'isIaUnavailable',
              isTrue,
            ),
          ),
        );
      },
    );
  });

  // ================================================= ApiEtudiantRepository
  group('ApiEtudiantRepository', () {
    test('accueil décode AccueilEtudiantOut', () async {
      final serveur = FauxServeur({
        'GET /api/me/accueil': Reponse(200, {
          'groupe': 'SIT2 – G1',
          'assiduite': 0.88,
          'absences': 6,
          'seances': 54,
          'serie': 6,
          'semaine': [
            'present',
            'present',
            'absent',
            'aujourdhui',
            'a_venir',
            'libre',
          ],
          'prochaine_seance': _seance(),
          'stats_modules': [
            {
              'module_id': 'sit204',
              'module': 'Conduite de projet',
              'absences': 3,
              'seances': 12,
              'seuil': 4,
            },
          ],
          'non_lues': 2,
        }),
      });
      final repo = ApiEtudiantRepository(clientPour(serveur));

      final a = await repo.accueil();

      expect(a.groupe, 'SIT2 – G1');
      expect(a.serie, 6);
      expect(a.semaine, hasLength(6));
      expect(a.nonLues, 2);
      expect(a.prochaineSeance?.id, 's1');
      expect((await repo.statsModules()).single.module, 'Conduite de projet');
    });

    test('mesAbsences filtre par statut', () async {
      final serveur = FauxServeur({
        'GET /api/absences': Reponse(200, [
          {
            'id': 's2__e1',
            'seance_id': 's2',
            'module': 'Cryptographie',
            'professeur': 'Pr. K. Benjelloun',
            'salle': 'Salle B12',
            'debut': '2026-12-05T10:30:00Z',
            'fin': '2026-12-05T12:15:00Z',
            'mode': 'visage',
            'statut': 'non_justifiee',
            'score': 1.18,
            'reclamation_id': null,
          },
        ]),
      });
      final repo = ApiEtudiantRepository(clientPour(serveur));

      final absences = await repo.mesAbsences(
        statut: AbsenceStatut.nonJustifiee,
      );

      expect(absences.single.statut, AbsenceStatut.nonJustifiee);
      expect(absences.single.etudiant, isNull);
      expect(serveur.derniere.queryParameters['statut'], 'non_justifiee');
    });

    test(
      'deposerReclamation envoie le motif et décode la réclamation',
      () async {
        final serveur = FauxServeur({
          'POST /api/reclamations': Reponse(201, _reclamation()),
        });
        final repo = ApiEtudiantRepository(clientPour(serveur));

        final r = await repo.deposerReclamation(
          const ReclamationCreate(
            absenceId: 'a1',
            motifCode: 'erreur_reconnaissance',
            description: 'J\u2019étais au deuxième rang.',
          ),
        );

        expect(r.statut, ReclamationStatut.enAttente);
        expect(r.motif, 'Erreur de reconnaissance');
        final corps = serveur.derniere.data as Map<String, dynamic>;
        expect(corps['absence_id'], 'a1');
        expect(corps['motif'], 'erreur_reconnaissance');
      },
    );

    test('réclamation déjà déposée : erreur reclamation_existante', () async {
      final serveur = FauxServeur({
        'POST /api/reclamations': const Reponse(409, {
          'code': 'reclamation_existante',
          'message': 'Une réclamation existe déjà pour cette absence.',
        }),
      });
      final repo = ApiEtudiantRepository(clientPour(serveur));

      await _attendCode(
        repo.deposerReclamation(
          const ReclamationCreate(
            absenceId: 'a1',
            motifCode: 'autre',
            description: 'x',
          ),
        ),
        'reclamation_existante',
      );
    });

    test('mesNotifications ne demande que les non lues si besoin', () async {
      final serveur = FauxServeur({
        'GET /api/notifications': Reponse(200, [
          {
            'id': 'n1',
            'type': 'absence',
            'titre': 'Absence enregistrée',
            'message': 'Conduite de projet',
            'date': '2026-12-09T12:20:00Z',
            'lue': false,
          },
        ]),
      });
      final repo = ApiEtudiantRepository(clientPour(serveur));

      final toutes = await repo.mesNotifications();
      expect(toutes.single.lue, isFalse);
      expect(serveur.derniere.queryParameters.containsKey('non_lues'), isFalse);

      await repo.mesNotifications(nonLuesSeulement: true);
      expect(serveur.derniere.queryParameters['non_lues'], true);
    });

    test('marquerLue et toutMarquerLu appellent les bonnes routes', () async {
      final serveur = FauxServeur({
        'POST /api/notifications/n1/lire': const Reponse(204),
        'POST /api/notifications/lire-tout': const Reponse(204),
      });
      final repo = ApiEtudiantRepository(clientPour(serveur));

      await repo.marquerLue('n1');
      await repo.toutMarquerLu();

      expect(serveur.requetes.map((r) => r.path), [
        '/api/notifications/n1/lire',
        '/api/notifications/lire-tout',
      ]);
    });
  });

  // ===================================================== ApiAdminRepository
  group('ApiAdminRepository', () {
    test('dashboard décode DashboardOut', () async {
      final serveur = FauxServeur({
        'GET /api/admin/dashboard': const Reponse(200, {
          'taux_global': 0.88,
          'taux_semaine': [0.93, 0.89, 0.95, 0.86, 0.91, 0.78],
          'etudiants': 312,
          'professeurs': 24,
          'seances_semaine': 86,
          'reclamations_en_attente': 3,
          'groupes': [
            {
              'libelle': 'SIT2 – G1',
              'filiere': 'Sécurité IT',
              'effectif': 24,
              'taux': 0.91,
            },
          ],
          'enrolement': [
            {
              'groupe_id': 'sit2-g1',
              'groupe': 'SIT2 – G1',
              'enroles': 21,
              'total': 24,
            },
          ],
          'journal': [
            {
              'type': 'validation',
              'texte': 'Appel validé',
              'date': '2026-12-11T09:42:00Z',
            },
          ],
        }),
      });
      final repo = ApiAdminRepository(clientPour(serveur));

      final d = await repo.dashboard();

      expect(d.tauxGlobal, 0.88);
      expect(d.tauxSemaine, hasLength(6));
      expect(d.reclamationsEnAttente, 3);
      expect(d.totalEnroles, 21);
      expect(d.groupes.single.libelle, 'SIT2 – G1');
      expect(d.journal.single.type, JournalType.validation);
    });

    test('comptes transmet les filtres de recherche', () async {
      final serveur = FauxServeur({
        'GET /api/utilisateurs': const Reponse(200, []),
      });
      final repo = ApiAdminRepository(clientPour(serveur));

      await repo.comptes(
        role: Role.professeur,
        recherche: ' ben ',
        actif: true,
      );

      final q = serveur.derniere.queryParameters;
      expect(q['role'], 'professeur');
      expect(q['q'], 'ben');
      expect(q['actif'], true);
    });

    test('traiterReclamation renvoie la réclamation de la réponse', () async {
      final serveur = FauxServeur({
        'POST /api/reclamations/a1/traiter': Reponse(
          200,
          _reclamation(statut: 'acceptee'),
        ),
      });
      final repo = ApiAdminRepository(clientPour(serveur));

      final r = await repo.traiterReclamation(
        'a1',
        const TraiterRequest(
          decision: ReclamationStatut.acceptee,
          reponse: ' OK ',
        ),
      );

      expect(r.statut, ReclamationStatut.acceptee);
      final corps = serveur.derniere.data as Map<String, dynamic>;
      expect(corps['decision'], 'acceptee');
      expect(corps['reponse'], 'OK');
    });

    test(
      'traiterReclamation relit la réclamation si la réponse est vide',
      () async {
        final serveur = FauxServeur({
          'POST /api/reclamations/a1/traiter': const Reponse(204),
          'GET /api/reclamations/a1': Reponse(
            200,
            _reclamation(statut: 'refusee'),
          ),
        });
        final repo = ApiAdminRepository(clientPour(serveur));

        final r = await repo.traiterReclamation(
          'a1',
          const TraiterRequest(decision: ReclamationStatut.refusee),
        );

        expect(r.statut, ReclamationStatut.refusee);
        expect(serveur.requetes, hasLength(2));
      },
    );

    test('paramètres : lecture puis enregistrement', () async {
      const json = {
        'seuil_bas': 0.9,
        'seuil_haut': 1.1,
        'voix_seuil_present': 0.75,
        'voix_seuil_verifier': 0.55,
        'poids_visage': 0.6,
        'poids_voix': 0.4,
        'seuil_absences': 4,
      };
      final serveur = FauxServeur({
        'GET /api/parametres': const Reponse(200, json),
        'PUT /api/parametres': Reponse(200, {
          'seuil_bas': 0.9,
          'seuil_haut': 1.1,
          'voix_seuil_present': 0.75,
          'voix_seuil_verifier': 0.55,
          'poids_visage': 0.6,
          'poids_voix': 0.4,
          'seuil_absences': 5,
        }),
      });
      final repo = ApiAdminRepository(clientPour(serveur));

      final lus = await repo.parametres();
      expect(lus.seuilBas, 0.9);

      final enregistres = await repo.enregistrerParametres(
        lus.copyWith(seuilAbsences: 5),
      );
      expect(enregistres.seuilAbsences, 5);
      expect(
        (serveur.derniere.data as Map<String, dynamic>)['seuil_absences'],
        5,
      );
    });
  });
}
