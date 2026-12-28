import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:record/record.dart';

import '../../../core/audio/segmentateur_vocal.dart';
import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';
import '../application/appel_controller.dart';
import 'package:flutter_tts/flutter_tts.dart';

class AppelVoixScreen extends ConsumerStatefulWidget {
  const AppelVoixScreen({super.key, required this.seanceId});

  final String seanceId;

  @override
  ConsumerState<AppelVoixScreen> createState() => _AppelVoixScreenState();
}

class _AppelVoixScreenState extends ConsumerState<AppelVoixScreen> with WidgetsBindingObserver {
  final AudioRecorder _micro = AudioRecorder();
  int _tour = 0;
  int _analysesEnCours = 0;
  bool _capture = false;
  bool _pause = false;
  bool _terminee = false;
  bool _validation = false;
  String? _erreur;
  final Map<String, ReconnaissanceResultat> _derniersResultats = {};
  Map<String, double> _derniersSeuils = const {};

  late final _tts = FlutterTts();
  bool _occupe = false;
  bool _permission = false;
  int _version = 0;
  Completer<Uint8List?>? _attente;
  String _phase = 'Le téléphone annoncera chaque nom. Attendez le signal visuel pour répondre.';

  List<Etudiant> get _etudiants =>
      ref.read(appelControllerProvider.notifier).etudiants;

  String? get _idAttendu =>
      _tour < _etudiants.length ? _etudiants[_tour].id : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _capture && !_pause) {
      _basculerPause();
    }
  }

  bool _actif(int version) =>
      mounted && _capture && !_pause && version == _version;

  void _interrompre() {
    _version++;
    final attente = _attente;
    if (attente != null && !attente.isCompleted) attente.complete(null);
    unawaited(_arreterVoix());
  }

  Future<void> _arreterVoix() async {
    try {
      await _tts.stop();
    } catch (_) {
      // Le moteur peut être indisponible sur cet appareil.
    }
  }

  Future<void> _demarrer() async {
    if (_permission || _capture || _etudiants.isEmpty) return;
    setState(() => _permission = true);
    try {
      if (!await _micro.hasPermission()) {
        if (mounted) setState(() => _erreur = 'Autorisez le microphone.');
        return;
      }
      if (!mounted) return;
      setState(() => _capture = true);
      unawaited(_boucle());
    } catch (_) {
      if (mounted) setState(() => _erreur = 'Microphone indisponible.');
    } finally {
      if (mounted) setState(() => _permission = false);
    }
  }

  Future<Uint8List?> _ecouter(int version, String id) async {
    final attente = Completer<Uint8List?>();
    _attente = attente;
    final segments = SegmentateurVocal(
      minimumTrames: 20,
      contexteCapture: () => ContexteSegmentVocal(
        etudiantAttenduId: id, etudiantsDejaReconnus: const [],
      ),
      onSegment: (wav, _) {
        if (_actif(version) && !attente.isCompleted) {
          attente.complete(wav);
        } else {
          wav.fillRange(0, wav.length, 0);
        }
      },
    );
    final flux = await _micro.startStream(const RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: SegmentateurVocal.frequence,
      numChannels: 1,
    ));
    StreamSubscription<Uint8List>? abonnement;
    try {
      if (!_actif(version)) return null;
      setState(() => _phase = 'Micro ouvert · Répondez maintenant (5 s)');
      abonnement = flux.listen((bloc) {
        if (_actif(version) && !attente.isCompleted) segments.ajouter(bloc);
      }, onError: (Object erreur) {
        if (!attente.isCompleted) attente.completeError(erreur);
      }, onDone: () {
        if (!attente.isCompleted) {
          attente.completeError(StateError('Micro interrompu'));
        }
      });
      final limite = Timer(const Duration(seconds: 5), () {
        if (attente.isCompleted) return;
        segments.terminer();
        if (!attente.isCompleted) attente.complete(null);
      });
      try {
        return await attente.future;
      } finally {
        limite.cancel();
      }
    } finally {
      _attente = null;
      try {
        await _micro.stop();
      } finally {
        await abonnement?.cancel();
      }
    }
  }

  Future<void> _boucle() async {
    if (_occupe || !_capture || _pause) return;
    _occupe = true;
    try {
      while (mounted && _capture && !_pause && _idAttendu != null) {
        final version = _version;
        final personne = _etudiants[_tour];
        final id = personne.id;
        Uint8List? audio;
        try {
          setState(() {
            _erreur = null;
            _phase = 'Annonce du nom · Micro coupé';
          });
          await _tts.awaitSpeakCompletion(true);
          final langue = await _tts.setLanguage('fr-FR');
          if (!_actif(version)) continue;
          if (langue != 1) throw StateError('Voix française indisponible');
          final fin = await _tts.speak('${personne.prenom} ${personne.nom}')
              .timeout(const Duration(seconds: 12));
          if (!_actif(version)) continue;
          if (fin != 1) throw StateError('Annonce interrompue');
          await Future<void>.delayed(const Duration(milliseconds: 350));
          if (!_actif(version)) continue;
          audio = await _ecouter(version, id);
          if (!_actif(version)) continue;
          var statut = PresenceStatus.aVerifier;
          if (audio != null) {
            setState(() {
              _phase = 'Vérification de la voix · Micro coupé';
              _analysesEnCours = 1;
            });
            final form = FormData()
              ..fields.add(MapEntry('seance_id', widget.seanceId))
              ..fields.add(MapEntry('etudiant_attendu_id', id))
              ..files.add(MapEntry('audio', MultipartFile.fromBytes(
                audio, filename: 'segment.wav',
                contentType: DioMediaType('audio', 'wav'),
              )));
            final brut = await ref.read(apiClientProvider)
                .postMultipart('/api/reconnaissance/voix/segment', formData: form);
            if (!_actif(version)) continue;
            if (brut is! Map) throw StateError('Réponse invalide');
            final resultat = Reconnaissance.fromJson(Map<String, dynamic>.from(brut));
            if (resultat.seanceId != widget.seanceId ||
                resultat.mode != AppelMode.voix ||
                resultat.resultats.length > 1 ||
                resultat.resultats.any((ligne) => ligne.etudiantId != id)) {
              throw StateError('Réponse incompatible avec la vérification 1:1');
            }
            _derniersSeuils = resultat.seuils;
            if (resultat.resultats.isNotEmpty) {
              final ligne = resultat.resultats.single;
              _derniersResultats[id] = ligne;
              if (ligne.statut == PresenceStatus.present) {
                statut = PresenceStatus.present;
              }
            }
          }
          ref.read(appelControllerProvider.notifier).marquer(id, statut);
          setState(() => _tour++);
        } catch (e) {
          if (!_actif(version)) continue;
          setState(() {
            _pause = true;
            _erreur = e is ApiException ? e.message :
                'Appel interrompu. Vérifiez la voix française, le micro et le serveur, puis reprenez.';
          });
          await _arreterVoix();
        } finally {
          if (audio != null) audio.fillRange(0, audio.length, 0);
          if (mounted) setState(() => _analysesEnCours = 0);
        }
      }
      if (mounted && _capture && _idAttendu == null) _terminerCapture();
    } finally {
      _occupe = false;
      if (!mounted) await _micro.dispose();
    }
  }

  void _basculerPause() {
    setState(() => _pause = !_pause);
    if (_pause) {
      _interrompre();
    } else {
      unawaited(_boucle());
    }
  }

  void _passer() {
    if (_idAttendu == null) return;
    _interrompre();
    setState(() => _tour++);
    if (_idAttendu == null) _terminerCapture();
  }

  void _revenir() {
    if (_tour == 0) return;
    _interrompre();
    setState(() => _tour--);
  }

  void _terminerCapture() {
    _interrompre();
    final controller = ref.read(appelControllerProvider.notifier);
    for (final etudiant in _etudiants) {
      if (ref.read(appelControllerProvider).statuts[etudiant.id] ==
          PresenceStatus.nonReconnu) {
        controller.marquer(etudiant.id, PresenceStatus.aVerifier);
      }
    }
    setState(() {
      _capture = false;
      _terminee = true;
      _erreur = null;
    });
  }

  Future<void> _valider() async {
    if (_validation) return;
    final state = ref.read(appelControllerProvider);
    final confirmer = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Valider l’appel vocal ?'),
        content: Text(
          '${state.presents} présent(s) et ${state.absents} absent(s) seront enregistrés.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Revoir'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
    if (confirmer != true || !mounted) return;
    setState(() => _validation = true);
    try {
      await ref.read(appelControllerProvider.notifier).validerAppel();
      if (mounted) context.go('/prof/appel/${widget.seanceId}/confirmation');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, icon: Icons.error_outline);
    } catch (e) {
      if (mounted) showToast(context, '$e', icon: Icons.error_outline);
    } finally {
      if (mounted) setState(() => _validation = false);
    }
  }

  String _libelle(PresenceStatus statut) => switch (statut) {
    PresenceStatus.present => 'Présent proposé',
    PresenceStatus.absent => 'Absent proposé · à confirmer',
    PresenceStatus.aVerifier => 'À vérifier',
    PresenceStatus.nonReconnu => 'Pas encore confirmé',
  };

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_capture) _interrompre();
    if (!_occupe) unawaited(_micro.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appel = ref.watch(appelControllerProvider);
    final controller = ref.read(appelControllerProvider.notifier);
    final etudiants = controller.etudiants;
    final courant = _tour < etudiants.length ? etudiants[_tour] : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Appel vocal')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Text(
              '${appel.seance?.module ?? ''} · ${appel.seance?.groupe ?? ''}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            if (!_capture && !_terminee)
              FilledButton.icon(
                onPressed: _permission || etudiants.isEmpty ? null : _demarrer,
                icon: const Icon(Icons.mic),
                label: const Text('Démarrer l’appel automatique'),
              ),
            if (courant != null && !_terminee) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Étudiant ${_tour + 1} sur ${etudiants.length} · attendu',
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${courant.prenom} ${courant.nom}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(_pause ? 'En pause · Reprendre pour répéter le nom' : _phase),
                    ],
                  ),
                ),
              ),
            ] else if (courant == null && !_terminee)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Le tour de parole est terminé. Vérifiez chaque étudiant ci-dessous.',
                  ),
                ),
              ),
            if (_capture)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _revenir,
                      icon: const Icon(Icons.skip_previous),
                      label: const Text('Revenir'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _passer,
                      icon: const Icon(Icons.skip_next),
                      label: const Text('Passer'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _basculerPause,
                      icon: Icon(_pause ? Icons.play_arrow : Icons.pause),
                      label: Text(_pause ? 'Reprendre' : 'Pause'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _terminerCapture,
                      icon: const Icon(Icons.stop),
                      label: const Text('Terminer'),
                    ),
                  ],
                ),
              ),
            if (_terminee)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Capture terminée. Confirmez manuellement les étudiants à vérifier : une voix non reconnue ne suffit pas à conclure à une absence.',
                  ),
                ),
              ),
            if (_erreur != null) ...[
              const SizedBox(height: 8),
              Text(
                _erreur!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (_analysesEnCours > 0) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(value: null),
              Text('Analyse de $_analysesEnCours segment(s) en cours…'),
            ],
            const SizedBox(height: 12),
            Text('Liste du groupe · ${etudiants.length} étudiant(s)'),
            const SizedBox(height: 8),
            for (final etudiant in etudiants)
              Card(
                color: _idAttendu == etudiant.id && !_terminee
                    ? Theme.of(context).colorScheme.primaryContainer
                    : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      ListTile(
                        title: Text('${etudiant.prenom} ${etudiant.nom}'),
                        subtitle: Text(
                          _libelle(
                            appel.statuts[etudiant.id] ??
                                PresenceStatus.nonReconnu,
                          ),
                        ),
                        leading: Icon(
                          _idAttendu == etudiant.id && !_terminee
                              ? Icons.record_voice_over
                              : Icons.person_outline,
                          color:
                              (appel.statuts[etudiant.id] ??
                                      PresenceStatus.nonReconnu) ==
                                  PresenceStatus.present
                              ? AppColors.palm
                              : AppColors.majorelle,
                        ),
                      ),
                      if (kDebugMode &&
                          _derniersResultats.containsKey(etudiant.id))
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'DEBUG · score ${_derniersResultats[etudiant.id]!.score?.toStringAsFixed(4) ?? "aucun"}'
                              ' · présent ≥ ${_derniersSeuils["present"]?.toStringAsFixed(2) ?? "?"}'
                              ' · à vérifier ≥ ${_derniersSeuils["verifier"]?.toStringAsFixed(2) ?? "?"}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ),
                      if (_terminee)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          child: Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: () => controller.marquer(
                                  etudiant.id,
                                  PresenceStatus.present,
                                ),
                                child: const Text('Confirmer présent'),
                              ),
                              OutlinedButton(
                                onPressed: () => controller.marquer(
                                  etudiant.id,
                                  PresenceStatus.absent,
                                ),
                                child: const Text('Marquer absent'),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed:
                  _terminee &&
                      appel.estDefinitif &&
                      !_validation &&
                      _analysesEnCours == 0
                  ? _valider
                  : null,
              icon: _validation
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.verified_outlined),
              label: Text(_validation ? 'Validation…' : 'Valider l’appel'),
            ),
          ],
        ),
      ),
    );
  }
}
