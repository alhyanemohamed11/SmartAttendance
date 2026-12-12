import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import 'prof_providers.dart';
import '../../../core/models/api_models.dart';
import '../../../core/models/requests.dart';

/// État de l'appel en cours (une seule séance à la fois).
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

  /// id étudiant → statut courant.
  final Map<String, PresenceStatus> statuts;
  final List<FaceMatch> matches;
  final int photos;

  /// Mode démo : simule l'indisponibilité du service IA (réponse 503).
  final bool simulerPanne;
  final DateTime? debut;

  int compter(PresenceStatus s) => statuts.values.where((v) => v == s).length;
  int get presents => compter(PresenceStatus.present);
  int get aVerifier => compter(PresenceStatus.aVerifier);
  int get absents => statuts.length - presents - aVerifier;
  int get total => statuts.length;

  AppelState copyWith({
    Seance? seance,
    AppelMode? mode,
    Map<String, PresenceStatus>? statuts,
    List<FaceMatch>? matches,
    int? photos,
    bool? simulerPanne,
    DateTime? debut,
  }) => AppelState(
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

  void demarrer(Seance s) {
    final etudiants = ref
        .read(profRepositoryProvider)
        .etudiantsDuGroupe(s.groupe);
    state = AppelState(
      seance: s,
      statuts: {for (final e in etudiants) e.id: PresenceStatus.absent},
      simulerPanne: state.simulerPanne,
      debut: DateTime.now(),
    );
  }

  List<Etudiant> etudiants = [];
  ValiderResultat? resultat;

  Future<void> charger(String id) async {
    final data = await ref.read(profRepositoryProvider).appel(id);
    if (data.seance.validee) throw StateError('Séance déjà validée.');
    etudiants = data.etudiants.map((e) => e.etudiant).toList();
    resultat = null;
    state = AppelState(
      seance: data.seance,
      mode: data.mode ?? AppelMode.manuel,
      statuts: {for (final e in data.etudiants) e.etudiant.id: e.statut},
      debut: DateTime.now(),
    );
  }

  List<StatutAppel> get _statuts => [
    for (final e in etudiants)
      StatutAppel(etudiantId: e.id, statut: state.statuts[e.id]!),
  ];

  Future<void> sauvegarder() async {
    await ref
        .read(profRepositoryProvider)
        .enregistrerBrouillon(
          state.seance!.id,
          BrouillonAppel(mode: AppelMode.manuel, statuts: _statuts),
        );
  }

  Future<void> validerManuel() async {
    final id = state.seance!.id;
    final r = await ref
        .read(profRepositoryProvider)
        .validerAppel(
          ValiderRequest(
            seanceId: id,
            mode: AppelMode.manuel,
            statuts: _statuts,
          ),
        );
    resultat = r;
    state = state.copyWith(seance: r.seance, mode: AppelMode.manuel);
    ref.invalidate(seancesDuJourProvider);
    ref.invalidate(seancesParDateProvider);
    ref.invalidate(historiqueProvider);
    ref.invalidate(seanceProvider(id));
    ref.invalidate(appelProvider(id));
  }

  void choisirMode(AppelMode m) => state = state.copyWith(mode: m);

  void setSimulerPanne(bool v) => state = state.copyWith(simulerPanne: v);

  void marquer(String id, PresenceStatus s) =>
      state = state.copyWith(statuts: {...state.statuts, id: s});

  void basculer(String id) {
    final present = state.statuts[id] == PresenceStatus.present;
    marquer(id, present ? PresenceStatus.absent : PresenceStatus.present);
  }

  void toutPresent() => state = state.copyWith(
    statuts: {for (final k in state.statuts.keys) k: PresenceStatus.present},
  );

  void ajouterPhoto() {
    if (state.photos < 5) state = state.copyWith(photos: state.photos + 1);
  }

  void retirerPhoto() {
    if (state.photos > 0) state = state.copyWith(photos: state.photos - 1);
  }

  void reinitialiserPhotos() => state = state.copyWith(photos: 0);

  void appliquerAnalyse(List<FaceMatch> m) => state = state.copyWith(
    matches: m,
    statuts: {for (final f in m) f.etudiant.id: f.statut},
  );

  /// À la validation : tout ce qui n'est pas « présent » devient « absent ».
  void finaliser() => state = state.copyWith(
    statuts: {
      for (final e in state.statuts.entries)
        e.key: e.value == PresenceStatus.present
            ? PresenceStatus.present
            : PresenceStatus.absent,
    },
  );
}

final appelControllerProvider = NotifierProvider<AppelController, AppelState>(
  AppelController.new,
);
