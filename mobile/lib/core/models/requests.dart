/// Corps des requêtes envoyées à l'API (`toJson`), conformes à
/// `docs/CONTRAT_API.md`. Les champs `null` sont omis du JSON.
library;

import 'models.dart';

String _iso(DateTime d) => d.toUtc().toIso8601String();

Map<String, dynamic> _sansNull(Map<String, dynamic> m) => {
      for (final e in m.entries)
        if (e.value != null) e.key: e.value,
    };

/// `UtilisateurCreate` : `POST /api/utilisateurs`.
class UtilisateurCreate {
  const UtilisateurCreate({
    required this.email,
    required this.prenom,
    required this.nom,
    required this.role,
    this.motDePasseInitial,
    this.departement,
    this.matricule,
    this.groupeId,
    this.actif = true,
  });

  final String email;
  final String prenom;
  final String nom;
  final Role role;

  /// Optionnel (8 caractères minimum) ; sinon le serveur en génère un.
  final String? motDePasseInitial;

  /// Requis pour un professeur ou un admin.
  final String? departement;

  /// Requis pour un étudiant.
  final String? matricule;
  final String? groupeId;
  final bool actif;

  Map<String, dynamic> toJson() => _sansNull({
        'email': email.trim().toLowerCase(),
        'prenom': prenom.trim(),
        'nom': nom.trim(),
        'role': role.api,
        'mot_de_passe_initial': motDePasseInitial,
        'departement': departement,
        'matricule': matricule,
        'groupe_id': groupeId,
        'actif': actif,
      });
}

/// `UtilisateurUpdate` : `PATCH /api/utilisateurs/{id}` (l'email est fixe).
class UtilisateurUpdate {
  const UtilisateurUpdate({
    this.prenom,
    this.nom,
    this.actif,
    this.departement,
    this.groupeId,
    this.matricule,
  });

  final String? prenom;
  final String? nom;
  final bool? actif;
  final String? departement;
  final String? groupeId;
  final String? matricule;

  Map<String, dynamic> toJson() => _sansNull({
        'prenom': prenom?.trim(),
        'nom': nom?.trim(),
        'actif': actif,
        'departement': departement,
        'groupe_id': groupeId,
        'matricule': matricule,
      });
}

class FiliereCreate {
  const FiliereCreate({required this.code, required this.libelle});

  final String code;
  final String libelle;

  Map<String, dynamic> toJson() =>
      {'code': code.trim(), 'libelle': libelle.trim()};
}

class GroupeCreate {
  const GroupeCreate({
    required this.code,
    required this.libelle,
    required this.filiereId,
    required this.anneeUniversitaire,
  });

  final String code;
  final String libelle;
  final String filiereId;

  /// Ex. `2026/2027`.
  final String anneeUniversitaire;

  Map<String, dynamic> toJson() => {
        'code': code.trim(),
        'libelle': libelle.trim(),
        'filiere_id': filiereId,
        'annee_universitaire': anneeUniversitaire.trim(),
      };
}

class ModuleCreate {
  const ModuleCreate({
    required this.code,
    required this.libelle,
    required this.filiereId,
    required this.heures,
  });

  final String code;
  final String libelle;
  final String filiereId;
  final int heures;

  Map<String, dynamic> toJson() => {
        'code': code.trim(),
        'libelle': libelle.trim(),
        'filiere_id': filiereId,
        'heures': heures,
      };
}

class AffectationCreate {
  const AffectationCreate({
    required this.professeurId,
    required this.moduleId,
    required this.groupeId,
  });

  final String professeurId;
  final String moduleId;
  final String groupeId;

  Map<String, dynamic> toJson() => {
        'professeur_id': professeurId,
        'module_id': moduleId,
        'groupe_id': groupeId,
      };
}

/// `SeanceCreate` : `POST /api/seances`.
class SeanceCreate {
  const SeanceCreate({
    required this.moduleId,
    required this.groupeId,
    required this.salle,
    required this.debut,
    required this.fin,
    this.professeurId,
  });

  final String moduleId;
  final String groupeId;
  final String salle;
  final DateTime debut;
  final DateTime fin;

  /// Obligatoire pour un admin ; ignoré (le professeur lui-même) sinon.
  final String? professeurId;

  Map<String, dynamic> toJson() => _sansNull({
        'module_id': moduleId,
        'groupe_id': groupeId,
        'professeur_id': professeurId,
        'salle': salle.trim(),
        'debut': _iso(debut),
        'fin': _iso(fin),
      });
}

/// Statut d'un étudiant dans un appel (brouillon ou validation).
class StatutAppel {
  const StatutAppel({
    required this.etudiantId,
    required this.statut,
    this.score,
  });

  final String etudiantId;
  final PresenceStatus statut;
  final double? score;

  Map<String, dynamic> toJson() => {
        'etudiant_id': etudiantId,
        'statut': statut.api,
        'score': score,
      };
}

/// `PUT /api/seances/{id}/appel` : enregistre le brouillon de l'appel.
class BrouillonAppel {
  const BrouillonAppel({required this.mode, required this.statuts});

  final AppelMode mode;
  final List<StatutAppel> statuts;

  Map<String, dynamic> toJson() => {
        'mode': mode.api,
        'statuts': [for (final s in statuts) s.toJson()],
      };
}

/// `ValiderRequest` : `POST /api/absences/valider`.
/// Seuls `present` et `absent` sont acceptés : le professeur tranche tous les
/// cas `a_verifier` et `non_reconnu` avant d'envoyer.
class ValiderRequest {
  const ValiderRequest({
    required this.seanceId,
    required this.mode,
    required this.statuts,
  });

  final String seanceId;
  final AppelMode mode;
  final List<StatutAppel> statuts;

  /// `true` si tous les statuts sont définitifs (`present` ou `absent`).
  bool get estDefinitif => statuts.every(
        (s) =>
            s.statut == PresenceStatus.present ||
            s.statut == PresenceStatus.absent,
      );

  Map<String, dynamic> toJson() => {
        'seance_id': seanceId,
        'mode': mode.api,
        'statuts': [for (final s in statuts) s.toJson()],
      };
}

/// `ReclamationCreate` : `POST /api/reclamations`.
class ReclamationCreate {
  const ReclamationCreate({
    required this.absenceId,
    required this.motifCode,
    required this.description,
    this.justificatifNom,
  });

  final String absenceId;

  /// `maladie`, `erreur_reconnaissance`, `retard_justifie` ou `autre`.
  final String motifCode;
  final String description;
  final String? justificatifNom;

  Map<String, dynamic> toJson() => _sansNull({
        'absence_id': absenceId,
        'motif': motifCode,
        'description': description.trim(),
        'justificatif_nom': justificatifNom,
      });
}

/// `TraiterRequest` : `POST /api/reclamations/{id}/traiter`.
class TraiterRequest {
  const TraiterRequest({required this.decision, this.reponse})
      : assert(decision != ReclamationStatut.enAttente);

  /// `acceptee` ou `refusee`.
  final ReclamationStatut decision;
  final String? reponse;

  Map<String, dynamic> toJson() => _sansNull({
        'decision': decision.api,
        'reponse': reponse?.trim(),
      });
}