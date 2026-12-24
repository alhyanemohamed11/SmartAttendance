import '../../../core/mock/mock_data.dart';
import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import 'gestion_repository.dart';

/// Gestion FICTIVE en mémoire, utilisée uniquement avec `USE_MOCK=true`.
///
/// Elle reproduit les règles d'intégrité du contrat API (codes uniques,
/// affectation obligatoire pour une séance, chevauchements, séance validée
/// protégée par confirmation) pour que les formulaires se comportent comme avec le
/// vrai serveur. Les données disparaissent à l'arrêt de l'application.
class FakeGestionRepository implements GestionRepository {
  FakeGestionRepository({this.latence = const Duration(milliseconds: 350)}) {
    _amorcer();
  }

  /// Délai simulé (mettre `Duration.zero` dans les tests).
  final Duration latence;

  final List<Filiere> _filieres = [];
  final List<Groupe> _groupes = [];
  final List<ModuleInfo> _modules = [];
  final List<Affectation> _affectations = [];
  final List<AppUser> _profs = [];
  final List<Seance> _seances = [];
  final Set<String> _emails = {};
  final Set<String> _matricules = {};
  int _seq = 100;

  Future<void> _attendre() => Future<void>.delayed(latence);

  // ------------------------------------------------------------- Données
  void _amorcer() {
    _filieres.addAll(const [
      Filiere(id: 'sit', code: 'SIT', libelle: 'Sécurité IT'),
      Filiere(id: 'irisi', code: 'IRISI', libelle: 'Ingénierie des SI'),
      Filiere(id: 'gi', code: 'GI', libelle: 'Génie informatique'),
    ]);
    _groupes.addAll(const [
      Groupe(
        id: 'sit2-g1',
        code: 'SIT2-G1',
        libelle: 'SIT2 – G1',
        filiereId: 'sit',
        filiere: 'Sécurité IT',
        anneeUniversitaire: '2026/2027',
        effectif: 24,
      ),
      Groupe(
        id: 'sit2-g2',
        code: 'SIT2-G2',
        libelle: 'SIT2 – G2',
        filiereId: 'sit',
        filiere: 'Sécurité IT',
        anneeUniversitaire: '2026/2027',
        effectif: 24,
      ),
      Groupe(
        id: 'irisi2',
        code: 'IRISI2',
        libelle: 'IRISI2',
        filiereId: 'irisi',
        filiere: 'Ingénierie des SI',
        anneeUniversitaire: '2026/2027',
        effectif: 30,
      ),
      Groupe(
        id: 'gi1-g1',
        code: 'GI1-G1',
        libelle: 'GI1 – G1',
        filiereId: 'gi',
        filiere: 'Génie informatique',
        anneeUniversitaire: '2026/2027',
        effectif: 32,
      ),
    ]);
    for (final m in MockData.modules) {
      _modules.add(
        ModuleInfo(
          id: m.code.toLowerCase(),
          code: m.code,
          libelle: m.libelle,
          filiere: m.filiere,
          filiereId: 'sit',
          heures: m.heures,
        ),
      );
    }
    final utilisateurs = MockData.utilisateurs();
    _profs.addAll(utilisateurs.where((u) => u.role == Role.professeur));
    _emails.addAll(utilisateurs.map((u) => u.email.toLowerCase()));
    _matricules.addAll(
      MockData.etudiants.map((e) => e.matricule.toUpperCase()),
    );

    for (final a in const [
      ('p1', 'sit201', 'sit2-g1'),
      ('p1', 'sit203', 'sit2-g1'),
      ('p3', 'sit202', 'sit2-g2'),
      ('p2', 'sit204', 'sit2-g1'),
      ('p4', 'sit205', 'sit2-g2'),
    ]) {
      _affectations.add(_construireAffectation(a.$1, a.$2, a.$3));
    }

    final now = DateTime.now();
    DateTime at(int jours, int h, int m) {
      final d = now.add(Duration(days: jours));
      return DateTime(d.year, d.month, d.day, h, m);
    }

    _seances.addAll([
      _construireSeance(
        id: 's1',
        moduleId: 'sit203',
        groupeId: 'sit2-g1',
        profId: 'p1',
        salle: 'Salle B12',
        debut: at(0, 8, 30),
        fin: at(0, 10, 15),
        validee: true,
        presents: 22,
        mode: AppelMode.manuel,
      ),
      _construireSeance(
        id: 's2',
        moduleId: 'sit201',
        groupeId: 'sit2-g1',
        profId: 'p1',
        salle: 'Salle B12',
        debut: at(0, 10, 30),
        fin: at(0, 12, 15),
      ),
      _construireSeance(
        id: 's3',
        moduleId: 'sit202',
        groupeId: 'sit2-g2',
        profId: 'p3',
        salle: 'Amphi 3',
        debut: at(0, 14, 30),
        fin: at(0, 16, 15),
      ),
      _construireSeance(
        id: 's4',
        moduleId: 'sit204',
        groupeId: 'sit2-g1',
        profId: 'p2',
        salle: 'Salle C4',
        debut: at(1, 8, 30),
        fin: at(1, 10, 15),
      ),
    ]);
  }

  static String _nomProf(AppUser p) => 'Pr. ${p.prenom[0]}. ${p.nom}';

  AppUser _prof(String id) => _profs.firstWhere(
    (p) => p.id == id,
    orElse: () => throw const GestionException(
      'Professeur introuvable.',
      code: 'introuvable',
    ),
  );

  ModuleInfo _module(String id) => _modules.firstWhere(
    (m) => m.id == id,
    orElse: () => throw const GestionException(
      'Module introuvable.',
      code: 'introuvable',
    ),
  );

  Groupe _groupe(String id) => _groupes.firstWhere(
    (g) => g.id == id,
    orElse: () => throw const GestionException(
      'Groupe introuvable.',
      code: 'introuvable',
    ),
  );

  Filiere _filiere(String id) => _filieres.firstWhere(
    (f) => f.id == id,
    orElse: () => throw const GestionException(
      'Filière introuvable.',
      code: 'introuvable',
    ),
  );

  Affectation _construireAffectation(
    String profId,
    String moduleId,
    String groupeId,
  ) {
    final p = _prof(profId);
    final m = _module(moduleId);
    final g = _groupe(groupeId);
    return Affectation(
      id: '${profId}__${moduleId}__$groupeId',
      prof: _nomProf(p),
      module: m.libelle,
      groupe: g.libelle,
      professeurId: profId,
      moduleId: moduleId,
      groupeId: groupeId,
    );
  }

  Seance _construireSeance({
    required String id,
    required String moduleId,
    required String groupeId,
    required String profId,
    required String salle,
    required DateTime debut,
    required DateTime fin,
    bool validee = false,
    int? presents,
    AppelMode? mode,
  }) {
    final m = _module(moduleId);
    final g = _groupe(groupeId);
    final p = _prof(profId);
    return Seance(
      id: id,
      module: m.libelle,
      groupe: g.libelle,
      salle: salle,
      debut: debut,
      fin: fin,
      effectif: g.effectif,
      presents: presents,
      mode: mode,
      validee: validee,
      moduleId: moduleId,
      groupeId: groupeId,
      professeurId: profId,
      professeur: _nomProf(p),
    );
  }

  static String _slug(String code) =>
      code.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '-');

  // -------------------------------------------------------------- Lectures
  @override
  Future<List<Filiere>> filieres() async {
    await _attendre();
    return List.of(_filieres);
  }

  @override
  Future<List<Groupe>> groupes({String? filiereId}) async {
    await _attendre();
    return [
      for (final g in _groupes)
        if (filiereId == null || g.filiereId == filiereId) g,
    ];
  }

  @override
  Future<List<ModuleInfo>> modules({String? filiereId}) async {
    await _attendre();
    return [
      for (final m in _modules)
        if (filiereId == null || m.filiereId == filiereId) m,
    ];
  }

  @override
  Future<List<Affectation>> affectations() async {
    await _attendre();
    return List.of(_affectations);
  }

  @override
  Future<List<AppUser>> professeurs() async {
    await _attendre();
    return [
      for (final p in _profs)
        if (p.actif) p,
    ];
  }

  @override
  Future<List<Seance>> seances() async {
    await _attendre();
    return List.of(_seances);
  }

  // ------------------------------------------------------------- Créations
  @override
  Future<Filiere> creerFiliere(FiliereCreate requete) async {
    await _attendre();
    final code = requete.code.trim();
    if (_filieres.any((f) => f.code.toLowerCase() == code.toLowerCase())) {
      throw const GestionException(
        'Une filière avec ce code existe déjà.',
        code: 'code_existant',
      );
    }
    final f = Filiere(
      id: _slug(code),
      code: code,
      libelle: requete.libelle.trim(),
    );
    _filieres.add(f);
    return f;
  }

  @override
  Future<Groupe> creerGroupe(GroupeCreate requete) async {
    await _attendre();
    final filiere = _filiere(requete.filiereId);
    final code = requete.code.trim();
    if (_groupes.any((g) => g.code.toLowerCase() == code.toLowerCase())) {
      throw const GestionException(
        'Un groupe avec ce code existe déjà.',
        code: 'code_existant',
      );
    }
    final g = Groupe(
      id: _slug(code),
      code: code,
      libelle: requete.libelle.trim(),
      filiereId: filiere.id,
      filiere: filiere.libelle,
      anneeUniversitaire: requete.anneeUniversitaire.trim(),
    );
    _groupes.add(g);
    return g;
  }

  @override
  Future<ModuleInfo> creerModule(ModuleCreate requete) async {
    await _attendre();
    final filiere = _filiere(requete.filiereId);
    final code = requete.code.trim();
    if (_modules.any((m) => m.code.toLowerCase() == code.toLowerCase())) {
      throw const GestionException(
        'Un module avec ce code existe déjà.',
        code: 'code_existant',
      );
    }
    final m = ModuleInfo(
      id: _slug(code),
      code: code,
      libelle: requete.libelle.trim(),
      filiere: filiere.libelle,
      filiereId: filiere.id,
      heures: requete.heures,
    );
    _modules.add(m);
    return m;
  }

  @override
  Future<Affectation> creerAffectation(AffectationCreate requete) async {
    await _attendre();
    final a = _construireAffectation(
      requete.professeurId,
      requete.moduleId,
      requete.groupeId,
    );
    if (_affectations.any((x) => x.id == a.id)) {
      throw const GestionException(
        'Cette affectation existe déjà.',
        code: 'affectation_existante',
      );
    }
    _affectations.add(a);
    return a;
  }

  @override
  Future<Seance> creerSeance(SeanceCreate requete) async {
    await _attendre();
    final profId = requete.professeurId;
    if (profId == null || profId.isEmpty) {
      throw const GestionException(
        'Choisissez un professeur.',
        code: 'validation_echouee',
      );
    }
    if (!requete.fin.isAfter(requete.debut)) {
      throw const GestionException(
        'L\u2019heure de fin doit être après le début.',
        code: 'validation_echouee',
      );
    }
    if (requete.fin.difference(requete.debut) > const Duration(hours: 6)) {
      throw const GestionException(
        'Une séance dure au maximum 6 h.',
        code: 'validation_echouee',
      );
    }
    final existe = _affectations.any(
      (a) =>
          a.professeurId == profId &&
          a.moduleId == requete.moduleId &&
          a.groupeId == requete.groupeId,
    );
    if (!existe) {
      throw const GestionException(
        'Aucune affectation pour ce professeur, ce module et ce groupe.',
        code: 'affectation_inexistante',
      );
    }
    final conflit = _seances.any(
      (s) =>
          (s.professeurId == profId || s.groupeId == requete.groupeId) &&
          s.debut.isBefore(requete.fin) &&
          requete.debut.isBefore(s.fin),
    );
    if (conflit) {
      throw const GestionException(
        'Ce professeur ou ce groupe a déjà une séance sur ce créneau.',
        code: 'conflit_horaire',
      );
    }
    final s = _construireSeance(
      id: 's${_seq++}',
      moduleId: requete.moduleId,
      groupeId: requete.groupeId,
      profId: profId,
      salle: requete.salle.trim(),
      debut: requete.debut,
      fin: requete.fin,
    );
    _seances.add(s);
    return s;
  }

  @override
  Future<void> supprimerSeance(
    String id, {
    bool confirmerValidee = false,
  }) async {
    await _attendre();
    final i = _seances.indexWhere((s) => s.id == id);
    if (i < 0) {
      throw const GestionException('Séance introuvable.', code: 'introuvable');
    }
    if (confirmerValidee && !_seances[i].validee) {
      throw const GestionException('Statut modifié.', code: 'statut_modifie');
    }
    if (_seances[i].validee && !confirmerValidee) {
      throw const GestionException(
        'L\u2019appel de cette séance est déjà validé.',
        code: 'seance_deja_validee',
      );
    }
    _seances.removeAt(i);
  }

  @override
  Future<UtilisateurCree> creerUtilisateur(UtilisateurCreate requete) async {
    await _attendre();
    final email = requete.email.trim().toLowerCase();
    if (_emails.contains(email)) {
      throw const GestionException(
        'Cet email est déjà utilisé.',
        code: 'email_existant',
      );
    }

    String detail;
    String? matricule;
    if (requete.role == Role.etudiant) {
      matricule = requete.matricule?.trim().toUpperCase();
      if (matricule == null || matricule.isEmpty || requete.groupeId == null) {
        throw const GestionException(
          'Matricule et groupe requis.',
          code: 'validation_echouee',
        );
      }
      if (_matricules.contains(matricule)) {
        throw const GestionException(
          'Ce matricule existe déjà.',
          code: 'matricule_existant',
        );
      }
      final g = _groupe(requete.groupeId!);
      detail = '${g.libelle} · $matricule';
    } else {
      final dep = requete.departement?.trim();
      if (dep == null || dep.isEmpty) {
        throw const GestionException(
          'Le département est requis.',
          code: 'validation_echouee',
        );
      }
      detail = dep;
    }

    final n = _seq++;
    final user = AppUser(
      id: 'n$n',
      prenom: requete.prenom.trim(),
      nom: requete.nom.trim(),
      email: email,
      role: requete.role,
      detail: detail,
      actif: requete.actif,
      avatarIndex: n % 8,
      departement: requete.role == Role.etudiant
          ? null
          : requete.departement?.trim(),
      groupeId: requete.role == Role.etudiant ? requete.groupeId : null,
      matricule: matricule,
      enroleVisage: requete.role == Role.etudiant ? false : null,
      enroleVoix: requete.role == Role.etudiant ? false : null,
    );
    _emails.add(email);
    if (matricule != null) _matricules.add(matricule);
    if (user.role == Role.professeur) _profs.add(user);
    return UtilisateurCree(
      utilisateur: user,
      motDePasseTemporaire: requete.motDePasseInitial == null
          ? 'Temp-$n-Fst'
          : null,
    );
  }

  @override
  Future<void> supprimerGroupe(String id) async {
    final g = _groupe(id);
    if (g.effectif > 0 ||
        _affectations.any((a) => a.groupeId == id) ||
        _seances.any((s) => s.groupeId == id)) {
      throw const GestionException(
        'Ce groupe est encore utilisé.',
        code: 'ressource_referencee',
      );
    }
    _groupes.remove(g);
  }

  @override
  Future<void> supprimerModule(String id) async {
    final m = _module(id);
    if (_affectations.any((a) => a.moduleId == id) ||
        _seances.any((s) => s.moduleId == id)) {
      throw const GestionException(
        'Ce module est encore utilisé.',
        code: 'ressource_referencee',
      );
    }
    _modules.remove(m);
  }

  @override
  Future<void> supprimerAffectation(String id) async {
    final a = _affectations.firstWhere(
      (a) => a.id == id,
      orElse: () => throw const GestionException(
        'Affectation introuvable.',
        code: 'introuvable',
      ),
    );
    if (_seances.any(
      (s) =>
          s.moduleId == a.moduleId &&
          s.groupeId == a.groupeId &&
          s.professeurId == a.professeurId,
    )) {
      throw const GestionException(
        'Cette affectation a encore des séances.',
        code: 'ressource_referencee',
      );
    }
    _affectations.remove(a);
  }
}
