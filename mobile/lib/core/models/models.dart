/// Modèles métier partagés (alignés sur les collections Firestore et sur les
/// schémas JSON de `docs/CONTRAT_API.md`).
///
/// Chaque modèle sait se construire depuis le JSON de l'API (`fromJson`).
/// Les champs d'affichage historiques (`module`, `groupe`, `prof`…) sont
/// conservés : les écrans existants n'ont pas à changer. Les identifiants
/// (`moduleId`, `groupeId`…) sont ajoutés en paramètres optionnels.
library;

import 'json_utils.dart';

// ======================================================= Énumérations API
//
// Chaque énumération a un code d'échange `api` (snake_case, voir
// CONTRAT_FIRESTORE.md §6) et une fonction `parseX` pour le décoder.

enum Role { admin, professeur, etudiant }

extension RoleX on Role {
  String get label => switch (this) {
        Role.admin => 'Administrateur',
        Role.professeur => 'Professeur',
        Role.etudiant => 'Étudiant',
      };

  /// Préfixe des routes de l'espace du rôle.
  String get home => switch (this) {
        Role.admin => '/admin',
        Role.professeur => '/prof',
        Role.etudiant => '/etudiant',
      };

  /// Code échangé avec l'API.
  String get api => switch (this) {
        Role.admin => 'admin',
        Role.professeur => 'professeur',
        Role.etudiant => 'etudiant',
      };
}

/// Rôle strict : un rôle inconnu est refusé (jamais de repli permissif).
Role parseRole(String? code) => switch (code) {
      'admin' => Role.admin,
      'professeur' => Role.professeur,
      'etudiant' => Role.etudiant,
      _ => throw FormatException('Rôle inconnu : $code'),
    };

enum AppelMode { manuel, visage, voix, combine }

extension AppelModeX on AppelMode {
  String get label => switch (this) {
        AppelMode.manuel => 'Manuel',
        AppelMode.visage => 'Visage',
        AppelMode.voix => 'Voix',
        AppelMode.combine => 'Combiné',
      };

  String get api => switch (this) {
        AppelMode.manuel => 'manuel',
        AppelMode.visage => 'visage',
        AppelMode.voix => 'voix',
        AppelMode.combine => 'combine',
      };
}

AppelMode parseAppelMode(String? code) => switch (code) {
      'visage' => AppelMode.visage,
      'voix' => AppelMode.voix,
      'combine' => AppelMode.combine,
      _ => AppelMode.manuel,
    };

AppelMode? parseAppelModeOrNull(Object? code) =>
    code is String ? parseAppelMode(code) : null;

/// Statut proposé / validé pour un étudiant pendant un appel.
enum PresenceStatus { present, aVerifier, nonReconnu, absent }

extension PresenceStatusX on PresenceStatus {
  String get api => switch (this) {
        PresenceStatus.present => 'present',
        PresenceStatus.aVerifier => 'a_verifier',
        PresenceStatus.nonReconnu => 'non_reconnu',
        PresenceStatus.absent => 'absent',
      };
}

PresenceStatus parsePresenceStatus(String? code) => switch (code) {
      'present' => PresenceStatus.present,
      'a_verifier' => PresenceStatus.aVerifier,
      'non_reconnu' => PresenceStatus.nonReconnu,
      _ => PresenceStatus.absent,
    };

enum AbsenceStatut { nonJustifiee, enReclamation, justifiee }

extension AbsenceStatutX on AbsenceStatut {
  String get api => switch (this) {
        AbsenceStatut.nonJustifiee => 'non_justifiee',
        AbsenceStatut.enReclamation => 'en_reclamation',
        AbsenceStatut.justifiee => 'justifiee',
      };
}

AbsenceStatut parseAbsenceStatut(String? code) => switch (code) {
      'en_reclamation' => AbsenceStatut.enReclamation,
      'justifiee' => AbsenceStatut.justifiee,
      _ => AbsenceStatut.nonJustifiee,
    };

enum ReclamationStatut { enAttente, acceptee, refusee }

extension ReclamationStatutX on ReclamationStatut {
  String get api => switch (this) {
        ReclamationStatut.enAttente => 'en_attente',
        ReclamationStatut.acceptee => 'acceptee',
        ReclamationStatut.refusee => 'refusee',
      };
}

ReclamationStatut parseReclamationStatut(String? code) => switch (code) {
      'acceptee' => ReclamationStatut.acceptee,
      'refusee' => ReclamationStatut.refusee,
      _ => ReclamationStatut.enAttente,
    };

enum NotifType { absence, reclamation, rappel, systeme }

extension NotifTypeX on NotifType {
  String get api => name;
}

NotifType parseNotifType(String? code) => switch (code) {
      'absence' => NotifType.absence,
      'reclamation' => NotifType.reclamation,
      'rappel' => NotifType.rappel,
      _ => NotifType.systeme,
    };

enum JournalType { validation, enrolement, compte, reclamation }

extension JournalTypeX on JournalType {
  String get api => name;
}

JournalType parseJournalType(String? code) => switch (code) {
      'validation' => JournalType.validation,
      'enrolement' => JournalType.enrolement,
      'reclamation' => JournalType.reclamation,
      _ => JournalType.compte,
    };

/// Jour de la semaine de l'étudiant (pastilles de l'accueil).
enum JourEtat { present, absent, aujourdhui, aVenir, libre }

extension JourEtatX on JourEtat {
  String get api => switch (this) {
        JourEtat.present => 'present',
        JourEtat.absent => 'absent',
        JourEtat.aujourdhui => 'aujourdhui',
        JourEtat.aVenir => 'a_venir',
        JourEtat.libre => 'libre',
      };
}

JourEtat parseJourEtat(String? code) => switch (code) {
      'present' => JourEtat.present,
      'absent' => JourEtat.absent,
      'aujourdhui' => JourEtat.aujourdhui,
      'a_venir' => JourEtat.aVenir,
      _ => JourEtat.libre,
    };

/// Motifs de réclamation : code API ↔ libellé affiché dans l'app.
const Map<String, String> motifsReclamation = {
  'maladie': 'Maladie',
  'erreur_reconnaissance': 'Erreur de reconnaissance',
  'retard_justifie': 'Retard justifié',
  'autre': 'Autre',
};

/// Libellé d'un motif à partir de son code (le code lui-même si inconnu).
String motifLabel(String? code) => motifsReclamation[code] ?? (code ?? '');

/// Code API d'un motif à partir de son libellé (`autre` si inconnu).
String motifCode(String label) {
  for (final e in motifsReclamation.entries) {
    if (e.value == label) return e.key;
  }
  return 'autre';
}

// =============================================================== Utilisateurs

class AppUser {
  const AppUser({
    required this.id,
    required this.prenom,
    required this.nom,
    required this.email,
    required this.role,
    this.detail = '',
    this.actif = true,
    this.avatarIndex = 0,
    this.departement,
    this.groupeId,
    this.matricule,
    this.enroleVisage,
    this.enroleVoix,
  });

  /// `UtilisateurOut` (CONTRAT_API.md §4.1).
  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as String,
        prenom: jsonStr(j['prenom']),
        nom: jsonStr(j['nom']),
        email: jsonStr(j['email']),
        role: parseRole(j['role'] as String?),
        detail: jsonStr(j['detail']),
        actif: jsonBool(j['actif'], true),
        avatarIndex: jsonInt(j['avatar_index']),
        departement: jsonStrOrNull(j['departement']),
        groupeId: jsonStrOrNull(j['groupe_id']),
        matricule: jsonStrOrNull(j['matricule']),
        enroleVisage: jsonBoolOrNull(j['enrole_visage']),
        enroleVoix: jsonBoolOrNull(j['enrole_voix']),
      );

  final String id;
  final String prenom;
  final String nom;
  final String email;
  final Role role;

  /// Groupe (étudiant) ou département (professeur / admin).
  final String detail;
  final bool actif;
  final int avatarIndex;

  /// Professeur / admin uniquement.
  final String? departement;

  /// Étudiant uniquement.
  final String? groupeId;
  final String? matricule;
  final bool? enroleVisage;
  final bool? enroleVoix;

  String get nomComplet => '$prenom $nom';
  String get initiales => _initiales(prenom, nom);

  AppUser copyWith({
    String? prenom,
    String? nom,
    String? detail,
    bool? actif,
    String? departement,
    String? groupeId,
    String? matricule,
    bool? enroleVisage,
    bool? enroleVoix,
  }) =>
      AppUser(
        id: id,
        prenom: prenom ?? this.prenom,
        nom: nom ?? this.nom,
        email: email,
        role: role,
        detail: detail ?? this.detail,
        actif: actif ?? this.actif,
        avatarIndex: avatarIndex,
        departement: departement ?? this.departement,
        groupeId: groupeId ?? this.groupeId,
        matricule: matricule ?? this.matricule,
        enroleVisage: enroleVisage ?? this.enroleVisage,
        enroleVoix: enroleVoix ?? this.enroleVoix,
      );
}

class Etudiant {
  const Etudiant({
    required this.id,
    required this.prenom,
    required this.nom,
    required this.matricule,
    required this.groupe,
    required this.avatarIndex,
    this.groupeId = '',
    this.enroleVisage = false,
    this.enroleVoix = false,
  });

  /// `EtudiantOut`, ou l'étudiant imbriqué d'une réclamation / absence
  /// (certains champs absents : valeurs par défaut).
  factory Etudiant.fromJson(Map<String, dynamic> j) => Etudiant(
        id: j['id'] as String,
        prenom: jsonStr(j['prenom']),
        nom: jsonStr(j['nom']),
        matricule: jsonStr(j['matricule']),
        groupe: jsonStr(j['groupe']),
        avatarIndex: jsonInt(j['avatar_index']),
        groupeId: jsonStr(j['groupe_id']),
        enroleVisage: jsonBool(j['enrole_visage']),
        enroleVoix: jsonBool(j['enrole_voix']),
      );

  final String id;
  final String prenom;
  final String nom;
  final String matricule;
  final String groupe;
  final int avatarIndex;
  final String groupeId;
  final bool enroleVisage;
  final bool enroleVoix;

  String get nomComplet => '$prenom $nom';
  String get initiales => _initiales(prenom, nom);

  Etudiant copyWith({bool? enroleVisage, bool? enroleVoix}) => Etudiant(
        id: id,
        prenom: prenom,
        nom: nom,
        matricule: matricule,
        groupe: groupe,
        avatarIndex: avatarIndex,
        groupeId: groupeId,
        enroleVisage: enroleVisage ?? this.enroleVisage,
        enroleVoix: enroleVoix ?? this.enroleVoix,
      );
}

String _initiales(String prenom, String nom) {
  final a = prenom.isNotEmpty ? prenom[0] : '';
  final b = nom.isNotEmpty ? nom[0] : '';
  return '$a$b'.toUpperCase();
}

// =============================================================== Référentiel

class Filiere {
  const Filiere({required this.id, required this.code, required this.libelle});

  factory Filiere.fromJson(Map<String, dynamic> j) => Filiere(
        id: j['id'] as String,
        code: jsonStr(j['code']),
        libelle: jsonStr(j['libelle']),
      );

  final String id;
  final String code;
  final String libelle;
}

class Groupe {
  const Groupe({
    required this.id,
    required this.code,
    required this.libelle,
    required this.filiereId,
    this.filiere = '',
    this.anneeUniversitaire = '',
    this.effectif = 0,
  });

  factory Groupe.fromJson(Map<String, dynamic> j) => Groupe(
        id: j['id'] as String,
        code: jsonStr(j['code']),
        libelle: jsonStr(j['libelle']),
        filiereId: jsonStr(j['filiere_id']),
        filiere: jsonStr(j['filiere']),
        anneeUniversitaire: jsonStr(j['annee_universitaire']),
        effectif: jsonInt(j['effectif']),
      );

  final String id;
  final String code;

  /// Libellé affiché, ex. « SIT2 – G1 ».
  final String libelle;
  final String filiereId;
  final String filiere;
  final String anneeUniversitaire;
  final int effectif;
}

class ModuleInfo {
  const ModuleInfo({
    required this.code,
    required this.libelle,
    required this.filiere,
    required this.heures,
    this.id = '',
    this.filiereId = '',
  });

  /// `ModuleOut`.
  factory ModuleInfo.fromJson(Map<String, dynamic> j) => ModuleInfo(
        id: j['id'] as String,
        code: jsonStr(j['code']),
        libelle: jsonStr(j['libelle']),
        filiere: jsonStr(j['filiere']),
        filiereId: jsonStr(j['filiere_id']),
        heures: jsonInt(j['heures']),
      );

  final String code;
  final String libelle;
  final String filiere;
  final int heures;
  final String id;
  final String filiereId;
}

class Affectation {
  const Affectation({
    required this.prof,
    required this.module,
    required this.groupe,
    this.id = '',
    this.professeurId = '',
    this.moduleId = '',
    this.groupeId = '',
  });

  /// `AffectationOut`.
  factory Affectation.fromJson(Map<String, dynamic> j) => Affectation(
        id: jsonStr(j['id']),
        prof: jsonStr(j['professeur']),
        module: jsonStr(j['module']),
        groupe: jsonStr(j['groupe']),
        professeurId: jsonStr(j['professeur_id']),
        moduleId: jsonStr(j['module_id']),
        groupeId: jsonStr(j['groupe_id']),
      );

  final String prof;
  final String module;
  final String groupe;
  final String id;
  final String professeurId;
  final String moduleId;
  final String groupeId;
}

// ================================================================== Séances

class Seance {
  const Seance({
    required this.id,
    required this.module,
    required this.groupe,
    required this.salle,
    required this.debut,
    required this.fin,
    this.effectif = 24,
    this.presents,
    this.mode,
    this.validee = false,
    this.moduleId = '',
    this.groupeId = '',
    this.professeurId = '',
    this.professeur = '',
  });

  /// `SeanceOut` (CONTRAT_API.md §4.3).
  factory Seance.fromJson(Map<String, dynamic> j) => Seance(
        id: j['id'] as String,
        module: jsonStr(j['module']),
        groupe: jsonStr(j['groupe']),
        salle: jsonStr(j['salle']),
        debut: jsonDate(j['debut']),
        fin: jsonDate(j['fin']),
        effectif: jsonInt(j['effectif']),
        presents: jsonIntOrNull(j['presents']),
        mode: parseAppelModeOrNull(j['mode']),
        validee: jsonBool(j['validee']),
        moduleId: jsonStr(j['module_id']),
        groupeId: jsonStr(j['groupe_id']),
        professeurId: jsonStr(j['professeur_id']),
        professeur: jsonStr(j['professeur']),
      );

  final String id;
  final String module;
  final String groupe;
  final String salle;
  final DateTime debut;
  final DateTime fin;
  final int effectif;
  final int? presents;
  final AppelMode? mode;
  final bool validee;
  final String moduleId;
  final String groupeId;
  final String professeurId;
  final String professeur;

  double? get taux {
    final p = presents;
    if (p == null || effectif == 0) return null;
    return p / effectif;
  }

  Seance copyWith({int? presents, AppelMode? mode, bool? validee}) => Seance(
        id: id,
        module: module,
        groupe: groupe,
        salle: salle,
        debut: debut,
        fin: fin,
        effectif: effectif,
        presents: presents ?? this.presents,
        mode: mode ?? this.mode,
        validee: validee ?? this.validee,
        moduleId: moduleId,
        groupeId: groupeId,
        professeurId: professeurId,
        professeur: professeur,
      );
}

/// Résultat du moteur de reconnaissance faciale pour un étudiant.
class FaceMatch {
  const FaceMatch({
    required this.etudiant,
    required this.statut,
    this.distance,
    this.confiance,
  });

  final Etudiant etudiant;
  final PresenceStatus statut;

  /// Distance euclidienne entre embeddings FaceNet (plus petit = plus proche).
  final double? distance;

  /// Confiance affichée (0–100).
  final int? confiance;
}

// ================================================================== Absences

class Absence {
  const Absence({
    required this.id,
    required this.module,
    required this.prof,
    required this.salle,
    required this.debut,
    required this.fin,
    required this.mode,
    required this.statut,
    this.seanceId = '',
    this.score,
    this.reclamationId,
    this.etudiant,
  });

  /// `AbsenceOut` (CONTRAT_API.md §4.6). `etudiant` n'est présent que dans
  /// les réponses destinées à un professeur ou à un admin.
  factory Absence.fromJson(Map<String, dynamic> j) => Absence(
        id: j['id'] as String,
        module: jsonStr(j['module']),
        prof: jsonStr(j['professeur']),
        salle: jsonStr(j['salle']),
        debut: jsonDate(j['debut']),
        fin: jsonDate(j['fin']),
        mode: parseAppelMode(j['mode'] as String?),
        statut: parseAbsenceStatut(j['statut'] as String?),
        seanceId: jsonStr(j['seance_id']),
        score: jsonDoubleOrNull(j['score']),
        reclamationId: jsonStrOrNull(j['reclamation_id']),
        etudiant: j['etudiant'] == null
            ? null
            : Etudiant.fromJson(j['etudiant'] as Map<String, dynamic>),
      );

  final String id;
  final String module;
  final String prof;
  final String salle;
  final DateTime debut;
  final DateTime fin;
  final AppelMode mode;
  final AbsenceStatut statut;
  final String seanceId;

  /// Distance (visage) ou similarité (voix) ; `null` en appel manuel.
  final double? score;
  final String? reclamationId;
  final Etudiant? etudiant;

  Absence copyWith({AbsenceStatut? statut, String? reclamationId}) => Absence(
        id: id,
        module: module,
        prof: prof,
        salle: salle,
        debut: debut,
        fin: fin,
        mode: mode,
        statut: statut ?? this.statut,
        seanceId: seanceId,
        score: score,
        reclamationId: reclamationId ?? this.reclamationId,
        etudiant: etudiant,
      );
}

class Reclamation {
  const Reclamation({
    required this.id,
    required this.etudiant,
    required this.module,
    required this.dateAbsence,
    required this.motif,
    required this.description,
    required this.creeLe,
    this.statut = ReclamationStatut.enAttente,
    this.reponse,
    this.justificatif,
    this.mode = AppelMode.visage,
    this.distance,
    this.absenceId = '',
    this.motifCode = '',
  });

  /// `ReclamationOut` (CONTRAT_API.md §4.7). Le code du motif est converti
  /// en libellé affichable ; le code d'origine reste dans [motifCode].
  factory Reclamation.fromJson(Map<String, dynamic> j) => Reclamation(
        id: j['id'] as String,
        etudiant: Etudiant.fromJson(j['etudiant'] as Map<String, dynamic>),
        module: jsonStr(j['module']),
        dateAbsence: jsonDate(j['date_absence']),
        motif: motifLabel(j['motif'] as String?),
        motifCode: jsonStr(j['motif']),
        description: jsonStr(j['description']),
        creeLe: jsonDate(j['cree_le']),
        statut: parseReclamationStatut(j['statut'] as String?),
        reponse: jsonStrOrNull(j['reponse']),
        justificatif: jsonStrOrNull(j['justificatif']),
        mode: parseAppelMode(j['mode'] as String?),
        distance: jsonDoubleOrNull(j['distance']),
        absenceId: jsonStr(j['absence_id']),
      );

  final String id;
  final Etudiant etudiant;
  final String module;
  final DateTime dateAbsence;

  /// Libellé du motif (« Maladie »…).
  final String motif;
  final String description;
  final DateTime creeLe;
  final ReclamationStatut statut;
  final String? reponse;
  final String? justificatif;
  final AppelMode mode;
  final double? distance;
  final String absenceId;

  /// Code du motif échangé avec l'API (`maladie`…).
  final String motifCode;

  Reclamation copyWith({ReclamationStatut? statut, String? reponse}) =>
      Reclamation(
        id: id,
        etudiant: etudiant,
        module: module,
        dateAbsence: dateAbsence,
        motif: motif,
        description: description,
        creeLe: creeLe,
        statut: statut ?? this.statut,
        reponse: reponse ?? this.reponse,
        justificatif: justificatif,
        mode: mode,
        distance: distance,
        absenceId: absenceId,
        motifCode: motifCode,
      );
}

// ============================================== Notifications, stats, journal

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.titre,
    required this.message,
    required this.date,
    this.lue = false,
  });

  /// `NotificationOut`.
  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'] as String,
        type: parseNotifType(j['type'] as String?),
        titre: jsonStr(j['titre']),
        message: jsonStr(j['message']),
        date: jsonDate(j['date']),
        lue: jsonBool(j['lue']),
      );

  final String id;
  final NotifType type;
  final String titre;
  final String message;
  final DateTime date;
  final bool lue;

  AppNotification copyWith({bool? lue}) => AppNotification(
        id: id,
        type: type,
        titre: titre,
        message: message,
        date: date,
        lue: lue ?? this.lue,
      );
}

class ModuleStat {
  const ModuleStat({
    required this.module,
    required this.absences,
    required this.seances,
    this.seuil = 4,
    this.moduleId = '',
  });

  /// Élément de `AccueilEtudiantOut.stats_modules`.
  factory ModuleStat.fromJson(Map<String, dynamic> j) => ModuleStat(
        moduleId: jsonStr(j['module_id']),
        module: jsonStr(j['module']),
        absences: jsonInt(j['absences']),
        seances: jsonInt(j['seances']),
        seuil: jsonInt(j['seuil'], 4),
      );

  final String module;
  final int absences;
  final int seances;

  /// Nombre d'absences à partir duquel l'étudiant est en situation critique.
  final int seuil;
  final String moduleId;

  double get assiduite => seances == 0 ? 1 : 1 - absences / seances;
  bool get alerte => absences >= seuil - 1;
}

class GroupeStat {
  const GroupeStat({
    required this.libelle,
    required this.filiere,
    required this.effectif,
    required this.taux,
  });

  /// Élément de `DashboardOut.groupes`.
  factory GroupeStat.fromJson(Map<String, dynamic> j) => GroupeStat(
        libelle: jsonStr(j['libelle']),
        filiere: jsonStr(j['filiere']),
        effectif: jsonInt(j['effectif']),
        taux: jsonDouble(j['taux']),
      );

  final String libelle;
  final String filiere;
  final int effectif;
  final double taux;
}

class JournalEntry {
  const JournalEntry({
    required this.type,
    required this.texte,
    required this.date,
  });

  /// `JournalOut`.
  factory JournalEntry.fromJson(Map<String, dynamic> j) => JournalEntry(
        type: parseJournalType(j['type'] as String?),
        texte: jsonStr(j['texte']),
        date: jsonDate(j['date']),
      );

  final JournalType type;
  final String texte;
  final DateTime date;
}