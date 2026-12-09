/// Modèles métier partagés (alignés sur les tables de la section 9 du
/// cahier des charges). En semaine 2, ils seront remplis par l'API FastAPI.
library;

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
}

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
  });

  final String id;
  final String prenom;
  final String nom;
  final String email;
  final Role role;

  /// Groupe (étudiant) ou département (professeur / admin).
  final String detail;
  final bool actif;
  final int avatarIndex;

  String get nomComplet => '$prenom $nom';
  String get initiales => _initiales(prenom, nom);
}

class Etudiant {
  const Etudiant({
    required this.id,
    required this.prenom,
    required this.nom,
    required this.matricule,
    required this.groupe,
    required this.avatarIndex,
  });

  final String id;
  final String prenom;
  final String nom;
  final String matricule;
  final String groupe;
  final int avatarIndex;

  String get nomComplet => '$prenom $nom';
  String get initiales => _initiales(prenom, nom);
}

String _initiales(String prenom, String nom) {
  final a = prenom.isNotEmpty ? prenom[0] : '';
  final b = nom.isNotEmpty ? nom[0] : '';
  return '$a$b'.toUpperCase();
}

enum AppelMode { manuel, visage, voix, combine }

extension AppelModeX on AppelMode {
  String get label => switch (this) {
        AppelMode.manuel => 'Manuel',
        AppelMode.visage => 'Visage',
        AppelMode.voix => 'Voix',
        AppelMode.combine => 'Combiné',
      };
}

/// Statut proposé / validé pour un étudiant pendant un appel.
enum PresenceStatus { present, aVerifier, nonReconnu, absent }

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
  });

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

enum AbsenceStatut { nonJustifiee, enReclamation, justifiee }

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
  });

  final String id;
  final String module;
  final String prof;
  final String salle;
  final DateTime debut;
  final DateTime fin;
  final AppelMode mode;
  final AbsenceStatut statut;

  Absence copyWith({AbsenceStatut? statut}) => Absence(
        id: id,
        module: module,
        prof: prof,
        salle: salle,
        debut: debut,
        fin: fin,
        mode: mode,
        statut: statut ?? this.statut,
      );
}

enum ReclamationStatut { enAttente, acceptee, refusee }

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
  });

  final String id;
  final Etudiant etudiant;
  final String module;
  final DateTime dateAbsence;
  final String motif;
  final String description;
  final DateTime creeLe;
  final ReclamationStatut statut;
  final String? reponse;
  final String? justificatif;
  final AppelMode mode;
  final double? distance;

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
      );
}

enum NotifType { absence, reclamation, rappel, systeme }

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.titre,
    required this.message,
    required this.date,
    this.lue = false,
  });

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
  });

  final String module;
  final int absences;
  final int seances;

  /// Nombre d'absences à partir duquel l'étudiant est en situation critique.
  final int seuil;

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

  final String libelle;
  final String filiere;
  final int effectif;
  final double taux;
}

enum JournalType { validation, enrolement, compte, reclamation }

class JournalEntry {
  const JournalEntry({
    required this.type,
    required this.texte,
    required this.date,
  });

  final JournalType type;
  final String texte;
  final DateTime date;
}

class ModuleInfo {
  const ModuleInfo({
    required this.code,
    required this.libelle,
    required this.filiere,
    required this.heures,
  });

  final String code;
  final String libelle;
  final String filiere;
  final int heures;
}

class Affectation {
  const Affectation({
    required this.prof,
    required this.module,
    required this.groupe,
  });

  final String prof;
  final String module;
  final String groupe;
}

/// Jour de la semaine de l'étudiant (pastilles de l'accueil).
enum JourEtat { present, absent, aujourdhui, aVenir, libre }
