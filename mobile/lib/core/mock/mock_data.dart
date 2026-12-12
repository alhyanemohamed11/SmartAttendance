import '../models/models.dart';

/// Données fictives de la semaine 1 (maquettes).
/// En semaine 2, les « Fake…Repository » seront remplacés par des appels Dio
/// vers FastAPI, sans toucher aux écrans.
class MockData {
  MockData._();

  static DateTime get _now => DateTime.now();

  static DateTime _at(int daysAgo, int h, int m) {
    final d = _now.subtract(Duration(days: daysAgo));
    return DateTime(d.year, d.month, d.day, h, m);
  }

  static DateTime _on(DateTime day, int h, int m) =>
      DateTime(day.year, day.month, day.day, h, m);

  static bool memeJour(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static const String g1 = 'SIT2 – G1';
  static const String g2 = 'SIT2 – G2';

  // ---------------------------------------------------------------- Étudiants
  static const List<List<String>> _noms = [
    ['Yasmine', 'El Idrissi'],
    ['Omar', 'Benali'],
    ['Salma', 'Ouazzani'],
    ['Ayoub', 'Tahiri'],
    ['Imane', 'Chraibi'],
    ['Hamza', 'Alaoui'],
    ['Khadija', 'Bennani'],
    ['Anas', 'Lahlou'],
    ['Nour', 'Amrani'],
    ['Mehdi', 'Berrada'],
    ['Ghita', 'Sefrioui'],
    ['Youssef', 'Ziani'],
    ['Hiba', 'Kettani'],
    ['Ilyas', 'Fassi'],
    ['Sara', 'Lamrani'],
    ['Adam', 'Tazi'],
    ['Rania', 'Belhaj'],
    ['Zakaria', 'Naciri'],
    ['Meryem', 'Skalli'],
    ['Achraf', 'Bouzid'],
    ['Lina', 'Mernissi'],
    ['Soufiane', 'Hajji'],
    ['Douae', 'Rami'],
    ['Reda', 'Filali'],
  ];

  static final List<Etudiant> etudiants = List<Etudiant>.generate(
    _noms.length,
    (i) => Etudiant(
      id: 'e${i + 1}',
      prenom: _noms[i][0],
      nom: _noms[i][1],
      matricule: 'SIT24-${(i + 1).toString().padLeft(3, '0')}',
      groupe: g1,
      avatarIndex: i % 8,
      // Les 3 derniers étudiants n'ont pas encore d'empreinte faciale.
      enroleVisage: i < 21,
    ),
  );

  static Etudiant etudiant(String id) =>
      etudiants.firstWhere((e) => e.id == id, orElse: () => etudiants.first);

  /// Les 3 derniers étudiants n'ont pas encore d'empreinte faciale.
  static Set<String> etudiantsEnroles() => {
    for (final e in etudiants.take(21)) e.id,
  };

  // ------------------------------------------------------------ Utilisateurs
  static const AppUser admin = AppUser(
    id: 'a1',
    prenom: 'Nadia',
    nom: 'Berrada',
    email: 'scolarite@fstg.ac.ma',
    role: Role.admin,
    detail: 'Service de scolarité',
    avatarIndex: 2,
  );

  static const AppUser prof = AppUser(
    id: 'p1',
    prenom: 'Karim',
    nom: 'Benjelloun',
    email: 'k.benjelloun@fstg.ac.ma',
    role: Role.professeur,
    detail: 'Département Informatique',
    avatarIndex: 1,
  );

  static const AppUser etudiantUser = AppUser(
    id: 'e1',
    prenom: 'Yasmine',
    nom: 'El Idrissi',
    email: 'y.elidrissi@fstg.ac.ma',
    role: Role.etudiant,
    detail: '$g1 · SIT24-001',
    avatarIndex: 0,
  );

  static AppUser userFor(Role role) => switch (role) {
    Role.admin => admin,
    Role.professeur => prof,
    Role.etudiant => etudiantUser,
  };

  static String emailDemo(Role role) => userFor(role).email;

  static List<AppUser> utilisateurs() => [
    for (final e in etudiants)
      AppUser(
        id: e.id,
        prenom: e.prenom,
        nom: e.nom,
        email:
            '${e.prenom[0].toLowerCase()}.${e.nom.toLowerCase().replaceAll(' ', '')}@fstg.ac.ma',
        role: Role.etudiant,
        detail: e.groupe,
        avatarIndex: e.avatarIndex,
        actif: e.id != 'e23',
      ),
    prof,
    const AppUser(
      id: 'p2',
      prenom: 'Hind',
      nom: 'Ouali',
      email: 'h.ouali@fstg.ac.ma',
      role: Role.professeur,
      detail: 'Département Informatique',
      avatarIndex: 5,
    ),
    const AppUser(
      id: 'p3',
      prenom: 'Rachid',
      nom: 'Squalli',
      email: 'r.squalli@fstg.ac.ma',
      role: Role.professeur,
      detail: 'Département Réseaux',
      avatarIndex: 3,
    ),
    const AppUser(
      id: 'p4',
      prenom: 'Leila',
      nom: 'Hamdouchi',
      email: 'l.hamdouchi@fstg.ac.ma',
      role: Role.professeur,
      detail: 'Département Droit & Gestion',
      avatarIndex: 6,
    ),
    admin,
    const AppUser(
      id: 'a2',
      prenom: 'Mounir',
      nom: 'Kabbaj',
      email: 'm.kabbaj@fstg.ac.ma',
      role: Role.admin,
      detail: 'Service informatique',
      avatarIndex: 4,
    ),
  ];

  // ----------------------------------------------------------------- Séances
  static List<Seance> seancesDuJour() => [
    Seance(
      id: 's1',
      module: 'Programmation mobile',
      groupe: g1,
      salle: 'Salle B12',
      debut: _at(0, 8, 30),
      fin: _at(0, 10, 15),
      presents: 22,
      mode: AppelMode.manuel,
      validee: true,
    ),
    Seance(
      id: 's2',
      module: 'Cryptographie',
      groupe: g1,
      salle: 'Salle B12',
      debut: _at(0, 10, 30),
      fin: _at(0, 12, 15),
    ),
    Seance(
      id: 's3',
      module: 'Sécurité des réseaux',
      groupe: g2,
      salle: 'Amphi 3',
      debut: _at(0, 14, 30),
      fin: _at(0, 16, 15),
    ),
  ];

  static const Map<int, List<(String, String, String, int, int)>> _semaine = {
    1: [
      ('Cryptographie', g1, 'Salle B12', 8, 30),
      ('Conduite de projet', g2, 'Salle C4', 10, 30),
    ],
    2: [
      ('Programmation mobile', g1, 'Salle B12', 8, 30),
      ('Cryptographie', g1, 'Salle B12', 10, 30),
      ('Sécurité des réseaux', g2, 'Amphi 3', 14, 30),
    ],
    3: [('Sécurité des réseaux', g1, 'Amphi 3', 10, 30)],
    4: [
      ('Cryptographie', g2, 'Salle B14', 8, 30),
      ('Programmation mobile', g2, 'Labo 2', 14, 30),
    ],
    5: [('Conduite de projet', g1, 'Salle C4', 10, 30)],
  };

  static final Map<String, Seance> _cache = {};

  /// Séances du professeur pour un jour donné.
  static List<Seance> seancesPour(DateTime day) {
    final today = _now;
    if (memeJour(day, today)) return seancesDuJour();
    final modeles = _semaine[day.weekday] ?? const [];
    final passe = day.isBefore(DateTime(today.year, today.month, today.day));
    final res = <Seance>[];
    for (var i = 0; i < modeles.length; i++) {
      final m = modeles[i];
      final debut = _on(day, m.$4, m.$5);
      final id = 'w${day.year}${day.month}${day.day}_$i';
      final s = Seance(
        id: id,
        module: m.$1,
        groupe: m.$2,
        salle: m.$3,
        debut: debut,
        fin: debut.add(const Duration(minutes: 105)),
        presents: passe ? 19 + (day.day + i) % 5 : null,
        mode: passe ? (i.isEven ? AppelMode.visage : AppelMode.manuel) : null,
        validee: passe,
      );
      _cache[id] = s;
      res.add(s);
    }
    return res;
  }

  static Seance? seanceById(String id) {
    for (final s in seancesDuJour()) {
      if (s.id == id) return s;
    }
    return _cache[id];
  }

  static List<Seance> historique() => [
    Seance(
      id: 'h1',
      module: 'Programmation mobile',
      groupe: g1,
      salle: 'Salle B12',
      debut: _at(0, 8, 30),
      fin: _at(0, 10, 15),
      presents: 22,
      mode: AppelMode.manuel,
      validee: true,
    ),
    Seance(
      id: 'h2',
      module: 'Cryptographie',
      groupe: g2,
      salle: 'Salle B14',
      debut: _at(1, 8, 30),
      fin: _at(1, 10, 15),
      presents: 23,
      mode: AppelMode.visage,
      validee: true,
    ),
    Seance(
      id: 'h3',
      module: 'Sécurité des réseaux',
      groupe: g1,
      salle: 'Amphi 3',
      debut: _at(1, 10, 30),
      fin: _at(1, 12, 15),
      presents: 21,
      mode: AppelMode.visage,
      validee: true,
    ),
    Seance(
      id: 'h4',
      module: 'Cryptographie',
      groupe: g1,
      salle: 'Salle B12',
      debut: _at(4, 8, 30),
      fin: _at(4, 10, 15),
      presents: 20,
      mode: AppelMode.visage,
      validee: true,
    ),
    Seance(
      id: 'h5',
      module: 'Conduite de projet',
      groupe: g2,
      salle: 'Salle C4',
      debut: _at(4, 10, 30),
      fin: _at(4, 12, 15),
      presents: 18,
      mode: AppelMode.manuel,
      validee: true,
    ),
    Seance(
      id: 'h6',
      module: 'Programmation mobile',
      groupe: g2,
      salle: 'Labo 2',
      debut: _at(6, 14, 30),
      fin: _at(6, 16, 15),
      presents: 24,
      mode: AppelMode.visage,
      validee: true,
    ),
    Seance(
      id: 'h7',
      module: 'Sécurité des réseaux',
      groupe: g2,
      salle: 'Amphi 3',
      debut: _at(7, 14, 30),
      fin: _at(7, 16, 15),
      presents: 22,
      mode: AppelMode.visage,
      validee: true,
    ),
    Seance(
      id: 'h8',
      module: 'Cryptographie',
      groupe: g1,
      salle: 'Salle B12',
      debut: _at(8, 10, 30),
      fin: _at(8, 12, 15),
      presents: 23,
      mode: AppelMode.manuel,
      validee: true,
    ),
  ];

  // --------------------------------------------------- Résultats IA (simulés)
  static const List<double> _distancesPresents = [
    0.52, 0.61, 0.58, 0.73, 0.66, 0.49, 0.81, 0.70, 0.55, //
    0.64, 0.77, 0.59, 0.84, 0.68, 0.62, 0.71, 0.57,
  ];
  static const List<double> _distancesVerif = [0.94, 1.02, 0.97];

  static int _confiance(double d) {
    final v = (100 - (d - 0.4) * 55).round();
    if (v > 99) return 99;
    if (v < 40) return 40;
    return v;
  }

  /// 17 présents proposés, 3 à vérifier, 4 non reconnus (dont 3 non enrôlés).
  static List<FaceMatch> analyseFaciale() {
    final res = <FaceMatch>[];
    for (var i = 0; i < etudiants.length; i++) {
      final e = etudiants[i];
      if (i < 17) {
        final d = _distancesPresents[i];
        res.add(
          FaceMatch(
            etudiant: e,
            statut: PresenceStatus.present,
            distance: d,
            confiance: _confiance(d),
          ),
        );
      } else if (i < 20) {
        final d = _distancesVerif[i - 17];
        res.add(
          FaceMatch(
            etudiant: e,
            statut: PresenceStatus.aVerifier,
            distance: d,
            confiance: _confiance(d),
          ),
        );
      } else {
        res.add(FaceMatch(etudiant: e, statut: PresenceStatus.nonReconnu));
      }
    }
    return res;
  }

  // ------------------------------------------------------------------- Admin
  static const List<double> tauxSemaine = [0.93, 0.89, 0.95, 0.86, 0.91, 0.78];

  static const List<GroupeStat> groupes = [
    GroupeStat(
      libelle: 'SIT2 – G1',
      filiere: 'Sécurité IT',
      effectif: 24,
      taux: 0.91,
    ),
    GroupeStat(
      libelle: 'SIT2 – G2',
      filiere: 'Sécurité IT',
      effectif: 24,
      taux: 0.84,
    ),
    GroupeStat(
      libelle: 'IRISI2',
      filiere: 'Ingénierie des SI',
      effectif: 30,
      taux: 0.88,
    ),
    GroupeStat(
      libelle: 'GI1 – G1',
      filiere: 'Génie informatique',
      effectif: 32,
      taux: 0.79,
    ),
  ];

  static List<JournalEntry> journal() => [
    JournalEntry(
      type: JournalType.validation,
      texte: 'Pr. Benjelloun a validé l\'appel · Programmation mobile',
      date: _now.subtract(const Duration(minutes: 18)),
    ),
    JournalEntry(
      type: JournalType.reclamation,
      texte: 'Nouvelle réclamation de Zakaria Naciri',
      date: _now.subtract(const Duration(hours: 2)),
    ),
    JournalEntry(
      type: JournalType.enrolement,
      texte: 'Empreinte faciale enregistrée · Lina Mernissi',
      date: _now.subtract(const Duration(hours: 5)),
    ),
    JournalEntry(
      type: JournalType.compte,
      texte: 'Compte créé · Pr. Leila Hamdouchi',
      date: _now.subtract(const Duration(days: 1, hours: 3)),
    ),
  ];

  static List<Reclamation> reclamations() => [
    Reclamation(
      id: 'r1',
      etudiant: etudiants[17],
      module: 'Cryptographie',
      dateAbsence: _at(1, 10, 30),
      motif: 'Erreur de reconnaissance',
      description: 'J\'étais présent au deuxième rang, je portais des lunettes ce jour-là.',
      creeLe: _now.subtract(const Duration(hours: 2)),
      mode: AppelMode.visage,
      distance: 1.18,
    ),
    Reclamation(
      id: 'r2',
      etudiant: etudiants[4],
      module: 'Sécurité des réseaux',
      dateAbsence: _at(2, 14, 30),
      motif: 'Maladie',
      description: 'Consultation médicale, certificat joint.',
      creeLe: _now.subtract(const Duration(hours: 20)),
      justificatif: 'certificat_medical.pdf',
      mode: AppelMode.manuel,
    ),
    Reclamation(
      id: 'r3',
      etudiant: etudiants[0],
      module: 'Cryptographie',
      dateAbsence: _at(6, 10, 30),
      motif: 'Retard justifié',
      description: 'Retard de 20 minutes dû au bus (ligne 12), arrivée avant la fin de l\'appel.',
      creeLe: _now.subtract(const Duration(days: 2)),
      justificatif: 'attestation_transport.jpg',
      mode: AppelMode.visage,
      distance: 1.24,
    ),
    Reclamation(
      id: 'r4',
      etudiant: etudiants[9],
      module: 'Conduite de projet',
      dateAbsence: _at(9, 10, 30),
      motif: 'Maladie',
      description: 'Grippe, certificat de 3 jours.',
      creeLe: _now.subtract(const Duration(days: 5)),
      statut: ReclamationStatut.acceptee,
      reponse: 'Certificat valide, absence justifiée.',
      justificatif: 'certificat.pdf',
      mode: AppelMode.manuel,
    ),
    Reclamation(
      id: 'r5',
      etudiant: etudiants[13],
      module: 'Programmation mobile',
      dateAbsence: _at(12, 8, 30),
      motif: 'Autre',
      description: 'Je pense avoir été oublié lors de l\'appel.',
      creeLe: _now.subtract(const Duration(days: 8)),
      statut: ReclamationStatut.refusee,
      reponse: 'Absence confirmée par le professeur.',
      mode: AppelMode.manuel,
    ),
  ];

  static const List<ModuleInfo> modules = [
    ModuleInfo(
      code: 'SIT201',
      libelle: 'Cryptographie',
      filiere: 'Sécurité IT',
      heures: 42,
    ),
    ModuleInfo(
      code: 'SIT202',
      libelle: 'Sécurité des réseaux',
      filiere: 'Sécurité IT',
      heures: 42,
    ),
    ModuleInfo(
      code: 'SIT203',
      libelle: 'Programmation mobile',
      filiere: 'Sécurité IT',
      heures: 36,
    ),
    ModuleInfo(
      code: 'SIT204',
      libelle: 'Conduite de projet',
      filiere: 'Sécurité IT',
      heures: 36,
    ),
    ModuleInfo(
      code: 'SIT205',
      libelle: 'Droit du numérique',
      filiere: 'Sécurité IT',
      heures: 24,
    ),
  ];

  static const List<Affectation> affectations = [
    Affectation(
      prof: 'Pr. K. Benjelloun',
      module: 'Cryptographie',
      groupe: 'SIT2 – G1',
    ),
    Affectation(
      prof: 'Pr. K. Benjelloun',
      module: 'Programmation mobile',
      groupe: 'SIT2 – G1',
    ),
    Affectation(
      prof: 'Pr. R. Squalli',
      module: 'Sécurité des réseaux',
      groupe: 'SIT2 – G2',
    ),
    Affectation(
      prof: 'Pr. H. Ouali',
      module: 'Conduite de projet',
      groupe: 'SIT2 – G1',
    ),
    Affectation(
      prof: 'Pr. L. Hamdouchi',
      module: 'Droit du numérique',
      groupe: 'SIT2 – G2',
    ),
  ];

  // ---------------------------------------------------------------- Étudiant
  static List<Absence> absencesEtudiant() => [
    Absence(
      id: 'ab1',
      module: 'Conduite de projet',
      prof: 'Pr. H. Ouali',
      salle: 'Salle C4',
      debut: _at(2, 10, 30),
      fin: _at(2, 12, 15),
      mode: AppelMode.visage,
      statut: AbsenceStatut.nonJustifiee,
    ),
    Absence(
      id: 'ab2',
      module: 'Cryptographie',
      prof: 'Pr. K. Benjelloun',
      salle: 'Salle B12',
      debut: _at(6, 10, 30),
      fin: _at(6, 12, 15),
      mode: AppelMode.visage,
      statut: AbsenceStatut.enReclamation,
    ),
    Absence(
      id: 'ab3',
      module: 'Conduite de projet',
      prof: 'Pr. H. Ouali',
      salle: 'Salle C4',
      debut: _at(13, 10, 30),
      fin: _at(13, 12, 15),
      mode: AppelMode.manuel,
      statut: AbsenceStatut.justifiee,
    ),
    Absence(
      id: 'ab4',
      module: 'Sécurité des réseaux',
      prof: 'Pr. R. Squalli',
      salle: 'Amphi 3',
      debut: _at(20, 14, 30),
      fin: _at(20, 16, 15),
      mode: AppelMode.visage,
      statut: AbsenceStatut.nonJustifiee,
    ),
    Absence(
      id: 'ab5',
      module: 'Conduite de projet',
      prof: 'Pr. H. Ouali',
      salle: 'Salle C4',
      debut: _at(35, 10, 30),
      fin: _at(35, 12, 15),
      mode: AppelMode.manuel,
      statut: AbsenceStatut.nonJustifiee,
    ),
    Absence(
      id: 'ab6',
      module: 'Cryptographie',
      prof: 'Pr. K. Benjelloun',
      salle: 'Salle B12',
      debut: _at(41, 10, 30),
      fin: _at(41, 12, 15),
      mode: AppelMode.manuel,
      statut: AbsenceStatut.justifiee,
    ),
  ];

  static const List<ModuleStat> moduleStats = [
    ModuleStat(module: 'Conduite de projet', absences: 3, seances: 12),
    ModuleStat(module: 'Cryptographie', absences: 2, seances: 14),
    ModuleStat(module: 'Sécurité des réseaux', absences: 1, seances: 12),
    ModuleStat(module: 'Programmation mobile', absences: 0, seances: 10),
    ModuleStat(module: 'Droit du numérique', absences: 0, seances: 6),
  ];

  static const int serieEnCours = 6;

  /// État des 6 jours ouvrés de la semaine courante pour l'étudiant.
  static List<JourEtat> semaineEtudiant() {
    final wd = _now.weekday; // 1 = lundi
    return List<JourEtat>.generate(6, (i) {
      final jour = i + 1;
      if (jour == 6) return JourEtat.libre;
      if (jour < wd) return jour == wd - 2 ? JourEtat.absent : JourEtat.present;
      if (jour == wd) return JourEtat.aujourdhui;
      return JourEtat.aVenir;
    });
  }

  static List<AppNotification> notificationsEtudiant() => [
    AppNotification(
      id: 'n1',
      type: NotifType.rappel,
      titre: 'Séance dans 30 minutes',
      message: 'Cryptographie · Salle B12 · 10:30',
      date: _now.subtract(const Duration(minutes: 25)),
    ),
    AppNotification(
      id: 'n2',
      type: NotifType.absence,
      titre: 'Absence enregistrée',
      message: 'Conduite de projet · validée par Pr. H. Ouali',
      date: _at(2, 12, 20),
    ),
    AppNotification(
      id: 'n3',
      type: NotifType.reclamation,
      titre: 'Réclamation reçue',
      message: 'Votre réclamation (Cryptographie) est en cours de traitement.',
      date: _at(5, 9, 10),
      lue: true,
    ),
    AppNotification(
      id: 'n4',
      type: NotifType.systeme,
      titre: 'Empreinte faciale active',
      message: 'Votre enrôlement biométrique a été effectué avec votre consentement.',
      date: _at(9, 15, 0),
      lue: true,
    ),
    AppNotification(
      id: 'n5',
      type: NotifType.reclamation,
      titre: 'Réclamation acceptée',
      message:
          'Absence du ${_at(13, 0, 0).day}/${_at(13, 0, 0).month} justifiée.',
      date: _at(12, 11, 30),
      lue: true,
    ),
  ];
}
