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
import '../application/progression_appel_vocal.dart';

class AppelVoixScreen extends ConsumerStatefulWidget {
  const AppelVoixScreen({super.key, required this.seanceId});

  final String seanceId;

  @override
  ConsumerState<AppelVoixScreen> createState() => _AppelVoixScreenState();
}

class _AppelVoixScreenState extends ConsumerState<AppelVoixScreen> {
  final AudioRecorder _micro = AudioRecorder();
  static const _progression = ProgressionAppelVocal();
  StreamSubscription<Uint8List>? _flux;
  int _tour = 0;
  int _analysesEnCours = 0;
  bool _capture = false;
  bool _pause = false;
  bool _terminee = false;
  bool _validation = false;
  String? _erreur;
  final Map<String, ReconnaissanceResultat> _derniersResultats = {};
  final Map<String, String> _retoursSegment = {};
  Map<String, double> _derniersSeuils = const {};

  late final SegmentateurVocal _segmentateur = SegmentateurVocal(
    contexteCapture: () {
      final reconnus = ref
          .read(appelControllerProvider)
          .statuts
          .entries
          .where((e) => e.value == PresenceStatus.present)
          .map((e) => e.key)
          .toList(growable: false);
      return ContexteSegmentVocal(
        etudiantAttenduId: _idAttendu,
        etudiantsDejaReconnus: reconnus,
      );
    },
    onSegment: (audio, contexte) {
      final attendu = contexte.etudiantAttenduId;
      if (attendu == null || _terminee) {
        audio.fillRange(0, audio.length, 0);
        return;
      }
      unawaited(_analyser(audio, attendu, contexte.etudiantsDejaReconnus));
    },
  );

  List<Etudiant> get _etudiants =>
      ref.read(appelControllerProvider.notifier).etudiants;

  String? get _idAttendu {
    if (_tour < 0 || _tour >= _etudiants.length) return null;
    return _etudiants[_tour].id;
  }

  Future<void> _demarrer() async {
    try {
      if (!await _micro.hasPermission()) {
        setState(() => _erreur = 'Autorisez le micro pour démarrer l’appel.');
        return;
      }
      final flux = await _micro.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: SegmentateurVocal.frequence,
          numChannels: 1,
        ),
      );
      _flux = flux.listen(
        (bloc) {
          if (_capture && !_pause) _segmentateur.ajouter(bloc);
        },
        onError: (_) {
          if (mounted) {
            setState(() => _erreur = 'Le flux du micro a été interrompu.');
          }
        },
      );
      if (mounted) {
        setState(() {
          _capture = true;
          _erreur = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _erreur = 'Démarrage du micro impossible.');
    }
  }

  Future<void> _basculerPause() async {
    try {
      if (_pause) {
        await _micro.resume();
        if (mounted) setState(() => _pause = false);
      } else {
        _segmentateur.terminer();
        await _micro.pause();
        if (mounted) setState(() => _pause = true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _erreur = 'Impossible de modifier la capture.');
      }
    }
  }

  void _passer() {
    if (_tour >= _etudiants.length) return;
    final statuts = ref.read(appelControllerProvider).statuts;
    final suivant = _progression.passer(
      courant: _tour,
      ids: _etudiants.map((e) => e.id).toList(growable: false),
      dejaTranches: statuts.entries
          .where(
            (e) =>
                e.value == PresenceStatus.present ||
                e.value == PresenceStatus.absent,
          )
          .map((e) => e.key)
          .toSet(),
    );
    setState(() => _tour = suivant);
  }

  void _revenir() {
    if (_tour > 0) setState(() => _tour--);
  }

  Future<void> _terminerCapture() async {
    if (!_capture || _terminee) return;
    setState(() {
      _capture = false;
      _pause = false;
    });
    try {
      await _micro.stop();
    } catch (_) {
      // La fermeture du flux suffit si le plugin a déjà arrêté la capture.
    }
    await _flux?.cancel();
    _flux = null;
    _segmentateur.terminer();
    final controller = ref.read(appelControllerProvider.notifier);
    for (final etudiant in _etudiants) {
      if (ref.read(appelControllerProvider).statuts[etudiant.id] ==
          PresenceStatus.nonReconnu) {
        // Un échec de reconnaissance vocale ne prouve pas une absence.
        // Laisser le professeur trancher dans l’écran de vérification.
        controller.marquer(etudiant.id, PresenceStatus.aVerifier);
      }
    }
    if (mounted) setState(() => _terminee = true);
  }

  Future<void> _analyser(
    Uint8List audio,
    String attenduCapture,
    List<String> reconnusCapture,
  ) async {
    if (mounted) {
      setState(() {
        _analysesEnCours++;
        _erreur = null;
      });
    }
    try {
      final form = FormData()
        ..fields.add(MapEntry('seance_id', widget.seanceId))
        ..fields.add(MapEntry('etudiant_attendu_id', attenduCapture))
        ..fields.addAll(
          reconnusCapture.map((id) => MapEntry('etudiants_reconnus', id)),
        )
        ..files.add(
          MapEntry(
            'audio',
            MultipartFile.fromBytes(
              audio,
              filename: 'segment.wav',
              contentType: DioMediaType('audio', 'wav'),
            ),
          ),
        );
      final reponse = await ref
          .read(apiClientProvider)
          .postMultipart('/api/reconnaissance/voix/segment', formData: form);
      if (reponse is! Map) throw StateError('Réponse vocale invalide.');
      final resultat = Reconnaissance.fromJson(
        Map<String, dynamic>.from(reponse),
      );
      if (resultat.seanceId != widget.seanceId ||
          resultat.mode != AppelMode.voix) {
        throw StateError('Réponse vocale associée à une autre séance.');
      }
      if (mounted) {
        setState(() {
          _derniersSeuils = resultat.seuils;
          for (final ligne in resultat.resultats) {
            _derniersResultats[ligne.etudiantId] = ligne;
          }
        });
      }
      final controller = ref.read(appelControllerProvider.notifier);
      var attenduReconnu = false;
      for (final ligne in resultat.resultats) {
        if (!_etudiants.any((e) => e.id == ligne.etudiantId)) continue;
        if (ligne.statut == PresenceStatus.present) {
          controller.marquer(ligne.etudiantId, PresenceStatus.present);
          if (ligne.etudiantId == attenduCapture) attenduReconnu = true;
        } else if (ligne.statut == PresenceStatus.aVerifier &&
            ref.read(appelControllerProvider).statuts[ligne.etudiantId] !=
                PresenceStatus.present) {
          controller.marquer(ligne.etudiantId, PresenceStatus.aVerifier);
        }
      }
      final attenduLigne = resultat.resultats
          .where((ligne) => ligne.etudiantId == attenduCapture)
          .firstOrNull;
      final autrePresent = resultat.resultats
          .where(
            (ligne) =>
                ligne.etudiantId != attenduCapture &&
                ligne.statut == PresenceStatus.present,
          )
          .firstOrNull;
      final retour = switch (attenduLigne?.statut) {
        PresenceStatus.present => 'Voix reconnue.',
        PresenceStatus.aVerifier =>
          'Voix détectée, mais correspondance incertaine. Vérifiez cet étudiant.',
        _ when autrePresent != null =>
          'Ce segment correspond plutôt à ${_nomEtudiant(autrePresent.etudiantId)}. '
              'L’étudiant attendu n’est pas confirmé ; réessayez si nécessaire.',
        _ => 'Aucune correspondance vocale pour cet étudiant sur ce segment. '
            'Réessayez : aucun statut absent n’est déduit de ce seul segment.',
      };
      if (mounted) {
        setState(() => _retoursSegment[attenduCapture] = retour);
      }
      // Une réponse tardive ne déplace jamais un attendu différent de celui
      // capturé avec ce segment. Un autre étudiant reconnu ne fait pas avancer.
      final prochain = attenduReconnu
          ? _progression.reponse(
              courant: _tour,
              attenduCapture: attenduCapture,
              etudiantReconnu: attenduCapture,
              ids: _etudiants.map((e) => e.id).toList(growable: false),
            )
          : null;
      if (prochain != null && mounted) {
        setState(
          () => _tour = _progression.passer(
            courant: _tour,
            ids: _etudiants.map((e) => e.id).toList(growable: false),
            dejaTranches: ref
                .read(appelControllerProvider)
                .statuts
                .entries
                .where(
                  (e) =>
                      e.value == PresenceStatus.present ||
                      e.value == PresenceStatus.absent,
                )
                .map((e) => e.key)
                .toSet(),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _erreur = 'Analyse impossible; aucun statut modifié.');
      }
    } finally {
      audio.fillRange(0, audio.length, 0);
      if (mounted) setState(() => _analysesEnCours--);
    }
  }

  String _nomEtudiant(String id) {
    for (final etudiant in _etudiants) {
      if (etudiant.id == id) return '${etudiant.prenom} ${etudiant.nom}';
    }
    return 'un autre étudiant';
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
    unawaited(_flux?.cancel() ?? Future<void>.value());
    unawaited(_micro.cancel().whenComplete(_micro.dispose));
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
                onPressed: _demarrer,
                icon: const Icon(Icons.mic),
                label: const Text('Démarrer l’appel'),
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
                      const Text(
                        'Appelez cet étudiant. L’appel vocal segmente automatiquement les réponses après un silence.',
                      ),
                      if (_retoursSegment.containsKey(courant.id)) ...[
                        const SizedBox(height: 10),
                        Text(
                          _retoursSegment[courant.id]!,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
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
