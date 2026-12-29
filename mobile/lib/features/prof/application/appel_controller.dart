
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../../core/models/api_models.dart';
import '../../../core/models/requests.dart';

import 'prof_providers.dart';

class AppelState {
  const AppelState({
    this.seance,
    this.mode = AppelMode.visage,
    this.statuts = const <String, PresenceStatus>{},
    this.matches = const <FaceMatch>[],
    this.photos = 0,
    this.simulerPanne = false,
    this.debut,
  });

  final Seance? seance;
  final AppelMode mode;

  final Map<String, PresenceStatus> statuts;
  final List<FaceMatch> matches;

  final int photos;
  final bool simulerPanne;
  final DateTime? debut;

  int compter(PresenceStatus s) =>
      statuts.values.where((v) => v == s).length;

  int get presents =>
      compter(PresenceStatus.present);

  int get absents =>
      compter(PresenceStatus.absent);

  int get aVerifier =>
      compter(PresenceStatus.aVerifier);

  int get nonReconnus =>
      compter(PresenceStatus.nonReconnu);

  int get incertains =>
      aVerifier + nonReconnus;

  int get total => statuts.length;

  bool get estDefinitif =>
      total > 0 &&
      statuts.values.every(
        (s) =>
            s == PresenceStatus.present ||
            s == PresenceStatus.absent,
      );

  AppelState copyWith({
    Seance? seance,
    AppelMode? mode,
    Map<String, PresenceStatus>? statuts,
    List<FaceMatch>? matches,
    int? photos,
    bool? simulerPanne,
    DateTime? debut,
  }) =>
      AppelState(
        seance: seance ?? this.seance,
        mode: mode ?? this.mode,
        statuts: statuts ?? this.statuts,
        matches: matches ?? this.matches,
        photos: photos ?? this.photos,
        simulerPanne: simulerPanne ?? this.simulerPanne,
        debut: debut ?? this.debut,
      );
}

class AppelController extends Notifier<AppelState> {
  @override
  AppelState build() => const AppelState();

  List<Etudiant> etudiants = [];
  bool _brouillonVoix = false;

  ValiderResultat? resultat;

  Future<void> charger(String id) async {
    final data =
        await ref.read(profRepositoryProvider).appel(id);

    if (data.seance.validee) {
      throw StateError('Séance déjà validée.');
    }

    _brouillonVoix = data.mode == AppelMode.voix;
    etudiants =
        data.etudiants.map((e) => e.etudiant).toList();

    resultat = null;

    state = AppelState(
      seance: data.seance,
      mode: data.mode ?? AppelMode.manuel,
      statuts: {
        for (final e in data.etudiants)
          e.etudiant.id: e.statut,
      },
      debut: DateTime.now(),
    );
  }

  List<StatutAppel> get _statuts => [
        for (final e in etudiants)
          StatutAppel(
            etudiantId: e.id,
            statut: state.statuts[e.id] ??
                PresenceStatus.nonReconnu,
          ),
      ];

  Future<void> sauvegarder() async {
    final seance = state.seance;

    if (seance == null) {
      throw StateError('Aucune séance sélectionnée.');
    }

    await ref
        .read(profRepositoryProvider)
        .enregistrerBrouillon(
          seance.id,
          BrouillonAppel(
            mode: state.mode,
            statuts: _statuts,
          ),
        );
  }

  Future<void> validerAppel() async {
    final seance = state.seance;

    if (seance == null) {
      throw StateError('Aucune séance sélectionnée.');
    }

    if (seance.validee) {
      throw StateError('Séance déjà validée.');
    }

    if (!state.estDefinitif ||
        state.statuts.length != etudiants.length ||
        etudiants.any(
          (e) => !state.statuts.containsKey(e.id),
        )) {
      throw StateError(
        'Tous les étudiants doivent être vérifiés.',
      );
    }

    final id = seance.id;

    final r = await ref
        .read(profRepositoryProvider)
        .validerAppel(
          ValiderRequest(
            seanceId: id,
            mode: state.mode,
            statuts: _statuts,
          ),
        );

    resultat = r;

    state = state.copyWith(seance: r.seance);

    ref.invalidate(seancesDuJourProvider);
    ref.invalidate(seancesParDateProvider);
    ref.invalidate(historiqueProvider);
    ref.invalidate(seanceProvider(id));
    ref.invalidate(appelProvider(id));
  }

  Future<void> validerManuel() async {
    choisirMode(AppelMode.manuel);
    await validerAppel();
  }

  void choisirMode(AppelMode m) {
    state = state.copyWith(mode: m);
  }

  /// Prépare le mode vocal sans convertir les étudiants non entendus en absents.
  void preparerAppelVoix() {
    if (_brouillonVoix) {
      state = state.copyWith(mode: AppelMode.voix, matches: const []);
      return;
    }
    _brouillonVoix = true;
    state = state.copyWith(
      mode: AppelMode.voix,
      statuts: {
        for (final etudiant in etudiants)
          etudiant.id: PresenceStatus.nonReconnu,
      },
      matches: const [],
    );
  }

  /// Remet tous les étudiants à `nonReconnu` pour recommencer l'appel vocal.
  void reinitialiserAppelVoix() {
    _brouillonVoix = true;
    state = state.copyWith(
      mode: AppelMode.voix,
      statuts: {
        for (final etudiant in etudiants)
          etudiant.id: PresenceStatus.nonReconnu,
      },
      matches: const [],
    );
  }

  /// Cumule les réponses successives, en gardant les constats antérieurs.
  void fusionnerResultatsVoix(Reconnaissance resultat) {
    if (resultat.mode != AppelMode.voix ||
        resultat.seanceId != state.seance?.id) {
      throw StateError('Réponse vocale associée à une autre séance.');
    }
    final ids = etudiants.map((e) => e.id).toSet();
    final recus = <String>{};
    final statuts = Map<String, PresenceStatus>.from(state.statuts);
    for (final r in resultat.resultats) {
      if (!ids.contains(r.etudiantId) || !recus.add(r.etudiantId) ||
          r.statut == PresenceStatus.absent) {
        throw StateError('Résultat vocal invalide.');
      }
      final precedent = statuts[r.etudiantId] ?? PresenceStatus.nonReconnu;
      if (precedent == PresenceStatus.aVerifier ||
          r.statut == PresenceStatus.aVerifier) {
        statuts[r.etudiantId] = PresenceStatus.aVerifier;
      } else if (precedent == PresenceStatus.present ||
          r.statut == PresenceStatus.present) {
        statuts[r.etudiantId] = PresenceStatus.present;
      } else {
        statuts[r.etudiantId] = PresenceStatus.nonReconnu;
      }
    }
    state = state.copyWith(mode: AppelMode.voix, statuts: statuts);
  }

  void setSimulerPanne(bool v) {
    state = state.copyWith(simulerPanne: v);
  }

  void marquer(String id, PresenceStatus s) {
    if (!etudiants.any((e) => e.id == id)) {
      throw StateError('Étudiant extérieur au groupe.');
    }

    state = state.copyWith(
      statuts: {
        ...state.statuts,
        id: s,
      },
    );
  }

  void basculer(String id) {
    final present =
        state.statuts[id] == PresenceStatus.present;

    marquer(
      id,
      present
          ? PresenceStatus.absent
          : PresenceStatus.present,
    );
  }

  void toutPresent() {
    state = state.copyWith(
      statuts: {
        for (final e in etudiants)
          e.id: PresenceStatus.present,
      },
    );
  }

  // Compatibilité avec l'ancien parcours de simulation.

  void ajouterPhoto() {
    if (state.photos < 5) {
      state = state.copyWith(
        photos: state.photos + 1,
      );
    }
  }

  void retirerPhoto() {
    if (state.photos > 0) {
      state = state.copyWith(
        photos: state.photos - 1,
      );
    }
  }

  void reinitialiserPhotos() {
    state = state.copyWith(photos: 0);
  }

  void appliquerAnalyse(List<FaceMatch> matches) {
    final ids = etudiants.map((e) => e.id).toSet();

    final parId = <String, FaceMatch>{};

    for (final match in matches) {
      final id = match.etudiant.id;

      if (!ids.contains(id) ||
          parId.containsKey(id) ||
          match.statut == PresenceStatus.absent) {
        throw StateError('Résultat IA invalide.');
      }

      parId[id] = match;
    }

    final complets = [
      for (final e in etudiants)
        parId[e.id] ??
            FaceMatch(
              etudiant: e,
              statut: PresenceStatus.nonReconnu,
            ),
    ];

    state = state.copyWith(
      matches: complets,
      statuts: {
        for (final m in complets)
          m.etudiant.id: m.statut,
      },
    );
  }

  // Vérification uniquement : aucune conversion
  // automatique en absence.
  void finaliser() {
    if (!state.estDefinitif) {
      throw StateError(
        'Vérifiez tous les statuts avant validation.',
      );
    }
  }
}

final appelControllerProvider =
    NotifierProvider<AppelController, AppelState>(
  AppelController.new,
);
