/// Réponses « composées » de l'API (plusieurs objets ou métadonnées), telles
/// que décrites dans `docs/CONTRAT_API.md`.
library;

import 'json_utils.dart';
import 'models.dart';

/// Confiance affichée (40–99) à partir d'une distance euclidienne FaceNet.
/// Même formule que les données fictives, pour un affichage identique.
int confianceFromDistance(double d) {
  final v = (100 - (d - 0.4) * 55).round();
  if (v > 99) return 99;
  if (v < 40) return 40;
  return v;
}

/// Un étudiant de la liste d'appel avec son statut courant (brouillon).
class AppelEtudiant {
  const AppelEtudiant({required this.etudiant, required this.statut});

  factory AppelEtudiant.fromJson(Map<String, dynamic> j) => AppelEtudiant(
    etudiant: Etudiant.fromJson(j),
    statut: parsePresenceStatus(j['statut'] as String?),
  );

  final Etudiant etudiant;
  final PresenceStatus statut;
}

/// `AppelOut` : `GET /api/seances/{id}/appel`.
class AppelData {
  const AppelData({required this.seance, required this.etudiants, this.mode});

  factory AppelData.fromJson(Map<String, dynamic> j) => AppelData(
    seance: Seance.fromJson(j['seance'] as Map<String, dynamic>),
    mode: parseAppelModeOrNull(j['mode']),
    etudiants: jsonList(j['etudiants'], AppelEtudiant.fromJson),
  );

  final Seance seance;
  final AppelMode? mode;
  final List<AppelEtudiant> etudiants;
}

/// `ValiderOut` : réponse de `POST /api/absences/valider`.
class ValiderResultat {
  const ValiderResultat({
    required this.seance,
    required this.presents,
    required this.absents,
    required this.absencesCreees,
    required this.notificationsEnvoyees,
  });

  factory ValiderResultat.fromJson(Map<String, dynamic> j) => ValiderResultat(
    seance: Seance.fromJson(j['seance'] as Map<String, dynamic>),
    presents: jsonInt(j['presents']),
    absents: jsonInt(j['absents']),
    absencesCreees: jsonInt(j['absences_creees']),
    notificationsEnvoyees: jsonInt(j['notifications_envoyees']),
  );

  final Seance seance;
  final int presents;
  final int absents;
  final int absencesCreees;
  final int notificationsEnvoyees;
}

/// `AccueilEtudiantOut` : `GET /api/me/accueil`.
class AccueilEtudiant {
  const AccueilEtudiant({
    required this.groupe,
    required this.assiduite,
    required this.absences,
    required this.seances,
    required this.serie,
    required this.semaine,
    required this.statsModules,
    this.prochaineSeance,
    this.nonLues = 0,
  });

  factory AccueilEtudiant.fromJson(Map<String, dynamic> j) => AccueilEtudiant(
    groupe: jsonStr(j['groupe']),
    assiduite: jsonDouble(j['assiduite'], 1),
    absences: jsonInt(j['absences']),
    seances: jsonInt(j['seances']),
    serie: jsonInt(j['serie']),
    semaine: [
      for (final e in (j['semaine'] as List? ?? const <Object?>[]))
        parseJourEtat(e as String?),
    ],
    prochaineSeance: j['prochaine_seance'] == null
        ? null
        : Seance.fromJson(j['prochaine_seance'] as Map<String, dynamic>),
    statsModules: jsonList(j['stats_modules'], ModuleStat.fromJson),
    nonLues: jsonInt(j['non_lues']),
  );

  final String groupe;

  /// 0 à 1.
  final double assiduite;
  final int absences;
  final int seances;

  /// Séances consécutives récentes sans absence.
  final int serie;

  /// Lundi à samedi.
  final List<JourEtat> semaine;
  final Seance? prochaineSeance;
  final List<ModuleStat> statsModules;
  final int nonLues;
}

/// Création d'un compte : `UtilisateurOut` + mot de passe généré (une seule
/// fois, jamais stocké) si l'admin n'en a pas fourni.
class UtilisateurCree {
  const UtilisateurCree({required this.utilisateur, this.motDePasseTemporaire});

  factory UtilisateurCree.fromJson(Map<String, dynamic> j) => UtilisateurCree(
    utilisateur: AppUser.fromJson(j),
    motDePasseTemporaire: jsonStrOrNull(j['mot_de_passe_temporaire']),
  );

  final AppUser utilisateur;
  final String? motDePasseTemporaire;
}

/// Une ligne de `ReconnaissanceOut.resultats`.
/// L'IA ne renvoie jamais `absent` : seulement `present`, `a_verifier` ou
/// `non_reconnu`. Le professeur tranche ensuite.
class ReconnaissanceResultat {
  const ReconnaissanceResultat({
    required this.etudiantId,
    required this.statut,
    this.score,
  });

  factory ReconnaissanceResultat.fromJson(Map<String, dynamic> j) =>
      ReconnaissanceResultat(
        etudiantId: j['etudiant_id'] as String,
        statut: parsePresenceStatus(j['statut'] as String?),
        score: jsonDoubleOrNull(j['score']),
      );

  final String etudiantId;
  final PresenceStatus statut;

  /// Distance (visage), similarité (voix) ou confiance (combiné) ;
  /// `null` si aucun candidat.
  final double? score;
}

/// `ReconnaissanceOut` (CONTRAT_API.md §5.2).
class Reconnaissance {
  const Reconnaissance({
    required this.seanceId,
    required this.mode,
    required this.metrique,
    required this.seuils,
    required this.resultats,
    this.nbPhotos = 0,
    this.nbVisagesDetectes = 0,
  });

  factory Reconnaissance.fromJson(Map<String, dynamic> j) => Reconnaissance(
    seanceId: jsonStr(j['seance_id']),
    mode: parseAppelMode(j['mode'] as String?),
    metrique: jsonStr(j['metrique']),
    seuils: {
      for (final e
          in (j['seuils'] as Map? ?? const <String, Object?>{}).entries)
        e.key as String: (e.value as num).toDouble(),
    },
    nbPhotos: jsonInt(j['nb_photos']),
    nbVisagesDetectes: jsonInt(j['nb_visages_detectes']),
    resultats: jsonList(j['resultats'], ReconnaissanceResultat.fromJson),
  );

  final String seanceId;
  final AppelMode mode;

  /// `distance_euclidienne`, `similarite_cosinus` ou `confiance_fusion`.
  final String metrique;

  /// Visage : `bas` / `haut`. Voix et combiné : `present` / `verifier`.
  final Map<String, double> seuils;
  final int nbPhotos;
  final int nbVisagesDetectes;
  final List<ReconnaissanceResultat> resultats;

  bool get estDistance => metrique == 'distance_euclidienne';
}

/// `EnrolementOut` : réponse des endpoints d'enrôlement.
class EnrolementResultat {
  const EnrolementResultat({
    required this.etudiantId,
    required this.modalite,
    required this.enrole,
    this.nbEchantillons = 0,
    this.qualite,
  });

  factory EnrolementResultat.fromJson(Map<String, dynamic> j) =>
      EnrolementResultat(
        etudiantId: jsonStr(j['etudiant_id']),
        modalite: jsonStr(j['modalite']),
        enrole: jsonBool(j['enrole']),
        nbEchantillons: jsonInt(j['nb_echantillons']),
        qualite: jsonDoubleOrNull(j['qualite']),
      );

  final String etudiantId;

  /// `visage` ou `voix`.
  final String modalite;
  final bool enrole;
  final int nbEchantillons;
  final double? qualite;

  /// Enrôlement facial réellement confirmé pour cet étudiant : le statut
  /// n'est actualisé dans l'application que dans ce cas.
  bool confirmePour(String id) =>
      etudiantId == id && modalite == 'visage' && enrole;
}

/// `ParametresOut` / `ParametresIn` : `GET` et `PUT /api/parametres`.
class Parametres {
  const Parametres({
    this.seuilBas = 0.90,
    this.seuilHaut = 1.10,
    this.voixSeuilPresent = 0.75,
    this.voixSeuilVerifier = 0.55,
    this.poidsVisage = 0.6,
    this.poidsVoix = 0.4,
    this.seuilAbsences = 4,
  });

  factory Parametres.fromJson(Map<String, dynamic> j) => Parametres(
    seuilBas: jsonDouble(j['seuil_bas'], 0.90),
    seuilHaut: jsonDouble(j['seuil_haut'], 1.10),
    voixSeuilPresent: jsonDouble(j['voix_seuil_present'], 0.75),
    voixSeuilVerifier: jsonDouble(j['voix_seuil_verifier'], 0.55),
    poidsVisage: jsonDouble(j['poids_visage'], 0.6),
    poidsVoix: jsonDouble(j['poids_voix'], 0.4),
    seuilAbsences: jsonInt(j['seuil_absences'], 4),
  );

  /// Visage : distance ≤ bas → présent proposé.
  final double seuilBas;

  /// Visage : bas < distance ≤ haut → à vérifier ; au-delà → non reconnu.
  final double seuilHaut;
  final double voixSeuilPresent;
  final double voixSeuilVerifier;
  final double poidsVisage;
  final double poidsVoix;

  /// Nombre d'absences à partir duquel un étudiant est en situation critique.
  final int seuilAbsences;

  /// Contraintes du contrat (`CONTRAT_API.md` §4.8). `null` si valide.
  String? get erreur {
    if (seuilBas < 0.5 || seuilBas >= seuilHaut || seuilHaut > 1.5) {
      return 'Les seuils visage doivent respecter 0,5 ≤ bas < haut ≤ 1,5.';
    }
    if (voixSeuilVerifier >= voixSeuilPresent) {
      return 'Le seuil vocal « à vérifier » doit être inférieur au seuil « présent ».';
    }
    if ((poidsVisage + poidsVoix - 1).abs() > 1e-6) {
      return 'Les poids visage et voix doivent totaliser 1.';
    }
    if (seuilAbsences < 1) {
      return 'Le seuil d\u2019absences doit être au moins 1.';
    }
    return null;
  }

  Parametres copyWith({
    double? seuilBas,
    double? seuilHaut,
    double? voixSeuilPresent,
    double? voixSeuilVerifier,
    double? poidsVisage,
    double? poidsVoix,
    int? seuilAbsences,
  }) => Parametres(
    seuilBas: seuilBas ?? this.seuilBas,
    seuilHaut: seuilHaut ?? this.seuilHaut,
    voixSeuilPresent: voixSeuilPresent ?? this.voixSeuilPresent,
    voixSeuilVerifier: voixSeuilVerifier ?? this.voixSeuilVerifier,
    poidsVisage: poidsVisage ?? this.poidsVisage,
    poidsVoix: poidsVoix ?? this.poidsVoix,
    seuilAbsences: seuilAbsences ?? this.seuilAbsences,
  );

  Map<String, dynamic> toJson() => {
    'seuil_bas': seuilBas,
    'seuil_haut': seuilHaut,
    'voix_seuil_present': voixSeuilPresent,
    'voix_seuil_verifier': voixSeuilVerifier,
    'poids_visage': poidsVisage,
    'poids_voix': poidsVoix,
    'seuil_absences': seuilAbsences,
  };
}
