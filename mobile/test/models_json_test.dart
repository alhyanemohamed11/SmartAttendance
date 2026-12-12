import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/models/api_models.dart';
import 'package:smart_attendance/core/models/models.dart';
import 'package:smart_attendance/core/models/requests.dart';

/// Exemples issus de docs/CONTRAT_API.md : si le contrat change, ces tests
/// doivent changer avec lui.
const _seanceJson = <String, dynamic>{
  'id': 's1',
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
  'presents': 22,
  'mode': 'manuel',
  'validee': true,
};

void main() {
  group('Énumérations', () {
    test('chaque code API se décode en la même valeur', () {
      for (final v in PresenceStatus.values) {
        expect(parsePresenceStatus(v.api), v);
      }
      for (final v in AppelMode.values) {
        expect(parseAppelMode(v.api), v);
      }
      for (final v in AbsenceStatut.values) {
        expect(parseAbsenceStatut(v.api), v);
      }
      for (final v in ReclamationStatut.values) {
        expect(parseReclamationStatut(v.api), v);
      }
      for (final v in NotifType.values) {
        expect(parseNotifType(v.api), v);
      }
      for (final v in JournalType.values) {
        expect(parseJournalType(v.api), v);
      }
      for (final v in JourEtat.values) {
        expect(parseJourEtat(v.api), v);
      }
      for (final v in Role.values) {
        expect(parseRole(v.api), v);
      }
    });

    test('codes snake_case attendus par le contrat', () {
      expect(PresenceStatus.aVerifier.api, 'a_verifier');
      expect(PresenceStatus.nonReconnu.api, 'non_reconnu');
      expect(AbsenceStatut.enReclamation.api, 'en_reclamation');
      expect(ReclamationStatut.enAttente.api, 'en_attente');
      expect(JourEtat.aVenir.api, 'a_venir');
    });

    test('un rôle inconnu est refusé', () {
      expect(() => parseRole('superadmin'), throwsFormatException);
      expect(() => parseRole(null), throwsFormatException);
    });

    test('motifs : code <-> libellé', () {
      expect(motifLabel('erreur_reconnaissance'), 'Erreur de reconnaissance');
      expect(motifCode('Retard justifié'), 'retard_justifie');
      expect(motifCode('Texte inconnu'), 'autre');
    });
  });

  group('Utilisateurs et étudiants', () {
    test('UtilisateurOut d\u2019un étudiant', () {
      final u = AppUser.fromJson({
        'id': 'uid123',
        'email': 'y.elidrissi@fstg.ac.ma',
        'prenom': 'Yasmine',
        'nom': 'El Idrissi',
        'role': 'etudiant',
        'actif': true,
        'detail': 'SIT2 – G1 · SIT24-001',
        'departement': null,
        'avatar_index': 0,
        'groupe_id': 'sit2-g1',
        'matricule': 'SIT24-001',
        'enrole_visage': true,
        'enrole_voix': false,
      });
      expect(u.role, Role.etudiant);
      expect(u.nomComplet, 'Yasmine El Idrissi');
      expect(u.initiales, 'YE');
      expect(u.groupeId, 'sit2-g1');
      expect(u.enroleVisage, true);
      expect(u.enroleVoix, false);
      expect(u.departement, isNull);
    });

    test('UtilisateurOut d\u2019un professeur : champs étudiant nuls', () {
      final u = AppUser.fromJson({
        'id': 'p1',
        'email': 'k.benjelloun@fstg.ac.ma',
        'prenom': 'Karim',
        'nom': 'Benjelloun',
        'role': 'professeur',
        'actif': true,
        'detail': 'Département Informatique',
        'departement': 'Département Informatique',
        'avatar_index': 2,
        'groupe_id': null,
        'matricule': null,
        'enrole_visage': null,
        'enrole_voix': null,
      });
      expect(u.role, Role.professeur);
      expect(u.groupeId, isNull);
      expect(u.enroleVisage, isNull);
    });

    test('Etudiant imbriqué sans groupe : valeurs par défaut', () {
      final e = Etudiant.fromJson({
        'id': 'uid123',
        'prenom': 'Yasmine',
        'nom': 'El Idrissi',
        'matricule': 'SIT24-001',
      });
      expect(e.groupe, '');
      expect(e.avatarIndex, 0);
      expect(e.enroleVisage, false);
    });

    test('Etudiant.copyWith met à jour l\u2019enrôlement', () {
      final e = Etudiant.fromJson({
        'id': 'u',
        'prenom': 'A',
        'nom': 'B',
        'matricule': 'M',
      }).copyWith(enroleVisage: true);
      expect(e.enroleVisage, true);
      expect(e.enroleVoix, false);
    });

    test('création : mot de passe temporaire renvoyé une fois', () {
      final c = UtilisateurCree.fromJson({
        'id': 'n1',
        'email': 'a@b.ma',
        'prenom': 'A',
        'nom': 'B',
        'role': 'etudiant',
        'mot_de_passe_temporaire': 'Xk29-pQ71',
      });
      expect(c.motDePasseTemporaire, 'Xk29-pQ71');
      expect(c.utilisateur.id, 'n1');
    });
  });

  group('Séances', () {
    test('SeanceOut validée', () {
      final s = Seance.fromJson(_seanceJson);
      expect(s.module, 'Programmation mobile');
      expect(s.moduleId, 'sit203');
      expect(s.professeurId, 'p1');
      expect(s.mode, AppelMode.manuel);
      expect(s.validee, true);
      expect(s.taux, closeTo(22 / 24, 0.0001));
    });

    test('les dates ISO UTC sont lues sans décalage', () {
      final s = Seance.fromJson(_seanceJson);
      expect(s.debut.toUtc().hour, 8);
      expect(s.debut.toUtc().minute, 30);
      expect(s.fin.toUtc().hour, 10);
    });

    test('séance planifiée : presents et mode nuls', () {
      final s = Seance.fromJson({
        ..._seanceJson,
        'presents': null,
        'mode': null,
        'validee': false,
      });
      expect(s.presents, isNull);
      expect(s.mode, isNull);
      expect(s.taux, isNull);
      expect(s.validee, false);
    });

    test('copyWith conserve les identifiants', () {
      final s = Seance.fromJson({..._seanceJson, 'validee': false})
          .copyWith(validee: true, presents: 20, mode: AppelMode.visage);
      expect(s.validee, true);
      expect(s.moduleId, 'sit203');
      expect(s.groupeId, 'sit2-g1');
      expect(s.professeur, 'Pr. K. Benjelloun');
    });
  });

  group('Absences et réclamations', () {
    test('AbsenceOut avec étudiant (vue professeur / admin)', () {
      final a = Absence.fromJson({
        'id': 's2__uid123',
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
        'etudiant': {
          'id': 'uid123',
          'prenom': 'Yasmine',
          'nom': 'El Idrissi',
          'matricule': 'SIT24-001',
        },
      });
      expect(a.prof, 'Pr. K. Benjelloun');
      expect(a.mode, AppelMode.visage);
      expect(a.statut, AbsenceStatut.nonJustifiee);
      expect(a.score, closeTo(1.18, 0.0001));
      expect(a.reclamationId, isNull);
      expect(a.etudiant!.matricule, 'SIT24-001');
    });

    test('AbsenceOut sans étudiant (vue étudiant) + copyWith', () {
      final a = Absence.fromJson({
        'id': 's2__uid123',
        'seance_id': 's2',
        'module': 'Cryptographie',
        'professeur': 'Pr. X',
        'salle': 'B12',
        'debut': '2026-12-05T10:30:00Z',
        'fin': '2026-12-05T12:15:00Z',
        'mode': 'manuel',
        'statut': 'non_justifiee',
      });
      expect(a.etudiant, isNull);
      expect(a.score, isNull);
      final b = a.copyWith(statut: AbsenceStatut.enReclamation);
      expect(b.statut, AbsenceStatut.enReclamation);
      expect(b.seanceId, 's2');
    });

    test('ReclamationOut : le motif devient un libellé', () {
      final r = Reclamation.fromJson({
        'id': 's2__uid123',
        'absence_id': 's2__uid123',
        'etudiant': {
          'id': 'uid123',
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
        'statut': 'en_attente',
        'reponse': null,
        'justificatif': null,
        'mode': 'visage',
        'distance': 1.18,
      });
      expect(r.motif, 'Erreur de reconnaissance');
      expect(r.motifCode, 'erreur_reconnaissance');
      expect(r.statut, ReclamationStatut.enAttente);
      expect(r.etudiant.groupe, 'SIT2 – G1');
      expect(r.distance, closeTo(1.18, 0.0001));
      expect(r.reponse, isNull);
      final t = r.copyWith(
        statut: ReclamationStatut.acceptee,
        reponse: 'Validé.',
      );
      expect(t.statut, ReclamationStatut.acceptee);
      expect(t.absenceId, 's2__uid123');
      expect(t.motifCode, 'erreur_reconnaissance');
    });

    test('NotificationOut', () {
      final n = AppNotification.fromJson({
        'id': 'n1',
        'type': 'absence',
        'titre': 'Absence enregistrée',
        'message': 'Conduite de projet',
        'date': '2026-12-09T12:20:00Z',
        'lue': false,
      });
      expect(n.type, NotifType.absence);
      expect(n.lue, false);
      expect(n.copyWith(lue: true).lue, true);
    });
  });

  group('Accueil, appel, validation', () {
    test('AccueilEtudiantOut', () {
      final a = AccueilEtudiant.fromJson({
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
        'prochaine_seance': null,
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
      });
      expect(a.semaine, hasLength(6));
      expect(a.semaine[2], JourEtat.absent);
      expect(a.semaine[4], JourEtat.aVenir);
      expect(a.prochaineSeance, isNull);
      expect(a.statsModules.first.alerte, true);
      expect(a.nonLues, 2);
    });

    test('AppelOut : brouillon par étudiant', () {
      final d = AppelData.fromJson({
        'seance': {..._seanceJson, 'validee': false},
        'mode': 'visage',
        'etudiants': [
          {
            'id': 'uid123',
            'prenom': 'Yasmine',
            'nom': 'El Idrissi',
            'matricule': 'SIT24-001',
            'avatar_index': 0,
            'enrole_visage': true,
            'enrole_voix': false,
            'statut': 'a_verifier',
          },
          {
            'id': 'uid456',
            'prenom': 'Omar',
            'nom': 'Alami',
            'matricule': 'SIT24-002',
            'avatar_index': 1,
            'enrole_visage': false,
            'enrole_voix': false,
            'statut': 'absent',
          },
        ],
      });
      expect(d.mode, AppelMode.visage);
      expect(d.etudiants, hasLength(2));
      expect(d.etudiants[0].statut, PresenceStatus.aVerifier);
      expect(d.etudiants[1].etudiant.enroleVisage, false);
    });

    test('ValiderOut', () {
      final v = ValiderResultat.fromJson({
        'seance': _seanceJson,
        'presents': 22,
        'absents': 2,
        'absences_creees': 2,
        'notifications_envoyees': 2,
      });
      expect(v.absents, 2);
      expect(v.seance.validee, true);
    });
  });

  group('Reconnaissance IA (contrat figé)', () {
    final json = <String, dynamic>{
      'seance_id': 's2',
      'mode': 'visage',
      'metrique': 'distance_euclidienne',
      'seuils': {'bas': 0.90, 'haut': 1.10},
      'nb_photos': 3,
      'nb_visages_detectes': 22,
      'resultats': [
        {'etudiant_id': 'uid123', 'statut': 'present', 'score': 0.52},
        {'etudiant_id': 'uid456', 'statut': 'a_verifier', 'score': 1.02},
        {'etudiant_id': 'uid789', 'statut': 'non_reconnu', 'score': null},
      ],
    };

    test('ReconnaissanceOut', () {
      final r = Reconnaissance.fromJson(json);
      expect(r.mode, AppelMode.visage);
      expect(r.estDistance, true);
      expect(r.seuils['bas'], closeTo(0.90, 0.0001));
      expect(r.nbVisagesDetectes, 22);
      expect(r.resultats, hasLength(3));
      expect(r.resultats[1].statut, PresenceStatus.aVerifier);
      expect(r.resultats[2].score, isNull);
    });

    test('l\u2019IA ne produit jamais « absent »', () {
      final r = Reconnaissance.fromJson(json);
      final aucunAbsent = r.resultats.every(
        (x) => x.statut != PresenceStatus.absent,
      );
      expect(aucunAbsent, true);
    });

    test('confiance affichée depuis la distance', () {
      expect(confianceFromDistance(0.52), 93);
      expect(confianceFromDistance(1.18), 57);
      expect(confianceFromDistance(0.10), 99);
      expect(confianceFromDistance(3.0), 40);
    });

    test('EnrolementOut', () {
      final e = EnrolementResultat.fromJson({
        'etudiant_id': 'uid123',
        'modalite': 'visage',
        'enrole': true,
        'nb_echantillons': 1,
        'qualite': 0.97,
      });
      expect(e.enrole, true);
      expect(e.qualite, closeTo(0.97, 0.0001));
    });
  });

  group('Statistiques et référentiel', () {
    test('GroupeStat, JournalEntry', () {
      final g = GroupeStat.fromJson({
        'libelle': 'SIT2 – G1',
        'filiere': 'Sécurité IT',
        'effectif': 24,
        'taux': 0.91,
      });
      expect(g.taux, closeTo(0.91, 0.0001));
      final j = JournalEntry.fromJson({
        'type': 'validation',
        'texte': 'Pr. Benjelloun a validé l\u2019appel',
        'date': '2026-12-11T09:42:00Z',
      });
      expect(j.type, JournalType.validation);
    });

    test('Filiere, Groupe, ModuleInfo, Affectation', () {
      final f = Filiere.fromJson({
        'id': 'sit',
        'code': 'SIT',
        'libelle': 'Sécurité IT',
      });
      expect(f.code, 'SIT');
      final g = Groupe.fromJson({
        'id': 'sit2-g1',
        'code': 'SIT2-G1',
        'libelle': 'SIT2 – G1',
        'filiere_id': 'sit',
        'filiere': 'Sécurité IT',
        'annee_universitaire': '2026/2027',
        'effectif': 24,
      });
      expect(g.filiereId, 'sit');
      expect(g.effectif, 24);
      final m = ModuleInfo.fromJson({
        'id': 'sit201',
        'code': 'SIT201',
        'libelle': 'Cryptographie',
        'filiere_id': 'sit',
        'filiere': 'Sécurité IT',
        'heures': 42,
      });
      expect(m.heures, 42);
      expect(m.id, 'sit201');
      final a = Affectation.fromJson({
        'id': 'p1__sit201__sit2-g1',
        'professeur_id': 'p1',
        'professeur': 'Pr. K. Benjelloun',
        'module_id': 'sit201',
        'module': 'Cryptographie',
        'groupe_id': 'sit2-g1',
        'groupe': 'SIT2 – G1',
      });
      expect(a.prof, 'Pr. K. Benjelloun');
      expect(a.moduleId, 'sit201');
    });
  });

  group('Corps des requêtes', () {
    test('SeanceCreate : dates UTC, professeur_id omis pour un prof', () {
      final json = SeanceCreate(
        moduleId: 'sit202',
        groupeId: 'sit2-g2',
        salle: ' Amphi 3 ',
        debut: DateTime.utc(2026, 12, 14, 14, 30),
        fin: DateTime.utc(2026, 12, 14, 16, 15),
      ).toJson();
      expect(json['debut'], '2026-12-14T14:30:00.000Z');
      expect(json['salle'], 'Amphi 3');
      expect(json.containsKey('professeur_id'), false);
    });

    test('SeanceCreate : professeur_id présent pour un admin', () {
      final json = SeanceCreate(
        moduleId: 'm',
        groupeId: 'g',
        professeurId: 'p3',
        salle: 'S',
        debut: DateTime.utc(2026, 12, 14, 14),
        fin: DateTime.utc(2026, 12, 14, 15),
      ).toJson();
      expect(json['professeur_id'], 'p3');
    });

    test('UtilisateurCreate : email en minuscules, champs nuls omis', () {
      final json = const UtilisateurCreate(
        email: ' Prenom.Nom@FSTG.ac.ma ',
        prenom: 'Prénom',
        nom: 'Nom',
        role: Role.etudiant,
        matricule: 'SIT24-050',
        groupeId: 'sit2-g1',
      ).toJson();
      expect(json['email'], 'prenom.nom@fstg.ac.ma');
      expect(json['role'], 'etudiant');
      expect(json['matricule'], 'SIT24-050');
      expect(json.containsKey('mot_de_passe_initial'), false);
      expect(json.containsKey('departement'), false);
    });

    test('ValiderRequest : « à vérifier » n\u2019est pas définitif', () {
      const bon = ValiderRequest(
        seanceId: 's2',
        mode: AppelMode.visage,
        statuts: [
          StatutAppel(
            etudiantId: 'a',
            statut: PresenceStatus.present,
            score: 0.5,
          ),
          StatutAppel(etudiantId: 'b', statut: PresenceStatus.absent),
        ],
      );
      expect(bon.estDefinitif, true);
      final json = bon.toJson();
      expect(json['seance_id'], 's2');
      expect(json['mode'], 'visage');
      final statuts = json['statuts'] as List;
      expect(statuts, hasLength(2));
      expect((statuts[0] as Map)['statut'], 'present');
      expect((statuts[1] as Map)['score'], isNull);

      const pasPret = ValiderRequest(
        seanceId: 's2',
        mode: AppelMode.visage,
        statuts: [
          StatutAppel(etudiantId: 'a', statut: PresenceStatus.aVerifier),
        ],
      );
      expect(pasPret.estDefinitif, false);
    });

    test('BrouillonAppel', () {
      final json = const BrouillonAppel(
        mode: AppelMode.manuel,
        statuts: [StatutAppel(etudiantId: 'a', statut: PresenceStatus.present)],
      ).toJson();
      expect(json['mode'], 'manuel');
      expect((json['statuts'] as List), hasLength(1));
    });

    test('ReclamationCreate et TraiterRequest', () {
      final r = const ReclamationCreate(
        absenceId: 's2__uid123',
        motifCode: 'maladie',
        description: ' Certificat joint ',
      ).toJson();
      expect(r['motif'], 'maladie');
      expect(r['description'], 'Certificat joint');
      expect(r.containsKey('justificatif_nom'), false);

      final t = const TraiterRequest(
        decision: ReclamationStatut.refusee,
        reponse: 'Justificatif insuffisant.',
      ).toJson();
      expect(t['decision'], 'refusee');
    });

    test('Groupe, module, filière, affectation', () {
      expect(
        const GroupeCreate(
          code: 'SIT3-G1',
          libelle: 'SIT3 – G1',
          filiereId: 'sit',
          anneeUniversitaire: '2026/2027',
        ).toJson()['filiere_id'],
        'sit',
      );
      expect(
        const ModuleCreate(
          code: 'SIT301',
          libelle: 'Réseaux',
          filiereId: 'sit',
          heures: 36,
        ).toJson()['heures'],
        36,
      );
      expect(
        const AffectationCreate(
          professeurId: 'p1',
          moduleId: 'm1',
          groupeId: 'g1',
        ).toJson()['professeur_id'],
        'p1',
      );
      expect(
        const FiliereCreate(code: 'SIT', libelle: 'Sécurité IT').toJson(),
        {'code': 'SIT', 'libelle': 'Sécurité IT'},
      );
    });
  });
}
