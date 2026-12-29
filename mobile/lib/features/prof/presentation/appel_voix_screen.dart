import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:record/record.dart';
import '../../../core/audio/segmentateur_vocal.dart';
import '../../../core/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../application/appel_controller.dart';

bool reponsePresence(String texte) {
  final mot = texte.trim().toLowerCase()
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp(r'[.!,…\s]+$'), '');
  return const {'present', 'presente', 'presence'}.contains(mot);
}

bool reponseAbsence(String texte) {
  final mot = texte.trim().toLowerCase()
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp(r'[.!,…\s]+$'), '');
  return const {'absent', 'absente', 'absence'}.contains(mot);
}

class AppelVoixScreen extends ConsumerStatefulWidget {
  const AppelVoixScreen({super.key, required this.seanceId});
  final String seanceId;

  @override
  ConsumerState<AppelVoixScreen> createState() => _AppelVoixScreenState();
}

class _AppelVoixScreenState extends ConsumerState<AppelVoixScreen>
    with WidgetsBindingObserver {
  AudioRecorder? _micro;
  StreamSubscription<Uint8List>? _flux;
  Timer? _silence;
  Future<void> _file = Future.value();
  Future<void> _ecritures = Future.value();
  int _version = 0, _attente = 0, _revision = 0;
  bool _actif = false, _occupe = false, _sale = false;
  String? _nomEntendu;
  String _info = 'Appelez le nom complet affiché, puis attendez la réponse.';
  String _sauve = '';
  AppelController get _ctrl => ref.read(appelControllerProvider.notifier);
  List<Etudiant> get _liste => _ctrl.etudiants;

  List<Etudiant> _restants(AppelState st) => _liste.where(
      (e) => st.statuts[e.id] == PresenceStatus.nonReconnu).toList();

  bool _valide(int v) => mounted && v == _version && _actif &&
      ref.read(appelControllerProvider).seance?.id == widget.seanceId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_actif && state != AppLifecycleState.resumed) {
      unawaited(_pause('Écoute interrompue. Reprenez au nom affiché.'));
    }
  }

  void _sauvegarder() {
    final r = ++_revision;
    setState(() {
      _sale = true;
      _sauve = 'Sauvegarde…';
    });
    _ecritures = _ecritures.then((_) async {
      if (!mounted || r != _revision ||
          ref.read(appelControllerProvider).seance?.id != widget.seanceId) return;
      try {
        await _ctrl.sauvegarder();
        if (mounted && r == _revision) {
          setState(() {
            _sale = false;
            _sauve = 'Brouillon enregistré';
          });
        }
      } catch (_) {
        if (mounted && r == _revision) {
          setState(() => _sauve = 'Brouillon non enregistré. Réessayez.');
        }
      }
    });
  }

  void _noter(String id, PresenceStatus statut) {
    _silence?.cancel();
    _nomEntendu = null;
    _ctrl.marquer(id, statut);
    _sauvegarder();
    if (_actif && _restants(ref.read(appelControllerProvider)).isEmpty) {
      unawaited(_pause('Liste terminée. Vérifiez les résultats.'));
    }
  }

  void _attendre(String id, int v) {
    _nomEntendu = id;
    _silence?.cancel();
    void verifier() {
      if (!_valide(v) || _nomEntendu != id) return;
      if (_attente > 0) {
        _silence = Timer(const Duration(milliseconds: 300), verifier);
        return;
      }
      setState(() => _info = 'Réponse non confirmée. Vérifiez la ligne.');
      _noter(id, PresenceStatus.aVerifier);
    }
    _silence = Timer(const Duration(seconds: 5), verifier);
  }

  Future<void> _traiter(Uint8List wav, int v) async {
    if (!_valide(v)) return;
    final liste = _restants(ref.read(appelControllerProvider));
    if (liste.isEmpty) return;
    final premier = liste.first;
    final form = FormData.fromMap({
      'attendu': premier.nomComplet,
      if (liste.length > 1) 'suivant': liste[1].nomComplet,
      'audio': MultipartFile.fromBytes(wav, filename: 'segment.wav',
          contentType: DioMediaType('audio', 'wav')),
    });
    final brut = await ref.read(apiClientProvider).postMultipart(
      '/api/appel-continu/transcrire', formData: form,
      timeout: const Duration(seconds: 45),
    );
    if (!_valide(v)) return;
    final resultat = Map<String, dynamic>.from(brut as Map);
    final nom = resultat['nom'];
    final rep = resultat['reponse'];
    final texte = resultat['texte'] as String;
    var id = premier.id;
    if (nom == 'suivant' && liste.length > 1) {
      _noter(id, PresenceStatus.aVerifier);
      id = liste[1].id;
      _attendre(id, v);
    } else if (nom == 'actuel') {
      _attendre(id, v);
    }
    if (_nomEntendu == id && (rep == 'present' || rep == 'absent')) {
      setState(() => _info = 'Entendu · $texte');
      _noter(id, rep == 'present' ? PresenceStatus.present : PresenceStatus.absent);
    } else if (nom == 'actuel' || nom == 'suivant') {
      setState(() => _info = 'Nom reconnu · $texte. Réponse attendue.');
    } else {
      // Une phrase inconnue peut être le nom d’un autre étudiant.
      // Ne jamais affecter sa réponse au précédent.
      if (texte.isNotEmpty && _nomEntendu != null) {
        _nomEntendu = null;
        _silence?.cancel();
      }
      setState(() => _info = 'Non attribué · $texte. Répétez le nom complet.');
    }
  }

  void _ajouter(Uint8List wav, int v) {
    if (!_valide(v)) return;
    if (_attente >= 8) {
      unawaited(_pause('Serveur en retard. Reprenez au nom affiché.'));
      return;
    }
    setState(() => _attente++);
    _file = _file.then((_) async {
      try {
        await _traiter(wav, v);
      } catch (_) {
        if (_valide(v)) await _pause('Erreur de transcription. Vérifiez le serveur et reprenez.');
      } finally {
        wav.fillRange(0, wav.length, 0);
        if (_valide(v)) setState(() => _attente--);
      }
    });
  }

  Future<void> _commencer() async {
    if (_occupe || _actif) return;
    final v = ++_version;
    setState(() => _occupe = true);
    try {
      final micro = _micro ??= AudioRecorder();
      if (!await micro.hasPermission()) {
        if (mounted) setState(() => _info = 'Autorisez le microphone dans les réglages.');
        return;
      }
      if (!mounted || v != _version) return;
      final segmentateur = SegmentateurVocal(
        minimumTrames: 6,
        contexteCapture: () => const ContexteSegmentVocal(
          etudiantAttenduId: null, etudiantsDejaReconnus: []),
        onSegment: (wav, _) => _ajouter(wav, v),
      );
      final stream = await micro.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits, sampleRate: 16000, numChannels: 1,
      ));
      if (!mounted || v != _version) return;
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused) {
        await _micro?.stop();
        return;
      }
      setState(() {
        _actif = true;
        _info = 'Micro ouvert. Appelez le nom affiché. Faites une pause après la réponse.';
      });
      _flux = stream.listen(segmentateur.ajouter, onError: (Object e) {
        if (_valide(v)) unawaited(_pause('Erreur micro. Reprenez au nom affiché.'));
      }, onDone: () {
        if (_valide(v)) unawaited(_pause('Micro arrêté. Vérifiez la dernière réponse.'));
      });
    } catch (_) {
      if (mounted) await _pause('Micro indisponible. Vérifiez les autorisations.');
    } finally {
      if (mounted && v == _version) setState(() => _occupe = false);
    }
  }

  Future<void> _pause(String raison) async {
    _version++;
    _silence?.cancel();
    _nomEntendu = null;
    setState(() {
      _actif = false;
      _occupe = true;
      _attente = 0;
      _info = raison;
    });
    try {
      await _flux?.cancel();
    } catch (_) {}
    _flux = null;
    try {
      await _micro?.stop();
    } catch (_) {}
    if (mounted) setState(() => _occupe = false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _version++;
    _silence?.cancel();
    unawaited(_flux?.cancel());
    unawaited(_micro?.dispose());
    super.dispose();
  }

  Future<void> _valider() async {
    if (_actif || _occupe || _sale) return;
    setState(() => _occupe = true);
    try {
      await _ctrl.validerAppel();
      if (mounted) context.go('/prof/appel/${widget.seanceId}/confirmation');
    } catch (_) {
      _info = 'Validation impossible. Vérifiez la connexion et la séance.';
    } finally {
      if (mounted) setState(() => _occupe = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(appelControllerProvider);
    final reste = _restants(st);
    final libre = !_actif && !_occupe;
    final traites = _liste.where((e) => st.statuts[e.id] != PresenceStatus.nonReconnu);
    return PopScope(
      canPop: libre && (!_sale || _sauve.startsWith('Brouillon non')),
      child: Scaffold(
        appBar: AppBar(title: const Text('Appel vocal')),
        body: _liste.isEmpty || st.seance?.id != widget.seanceId
          ? const Center(child: Text('Aucune liste chargée pour cette séance.'))
          : SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
              Text('${st.presents} présents · ${st.absents} absents · ${st.aVerifier} à vérifier'),
              LinearProgressIndicator(value: 1 - reste.length / _liste.length),
              const SizedBox(height: 14),
              if (reste.isNotEmpty) ...[
                Text(reste.first.nomComplet, style: Theme.of(context).textTheme.headlineSmall),
                Text(reste.first.matricule),
                if (reste.length > 1) Text('Ensuite · ${reste[1].nomComplet}'),
                Text(_nomEntendu == null ? 'Nom attendu' : 'Réponse attendue'),
                FilledButton.icon(
                  icon: Icon(_actif ? Icons.pause : Icons.mic),
                  label: Text(_actif ? 'Pause · $_attente en cours' : 'Commencer / reprendre'),
                  onPressed: _occupe ? null : () {
                    if (_actif) {
                      unawaited(_pause('Pause. Les réponses en attente sont annulées.'));
                    } else {
                      unawaited(_commencer());
                    }
                  },
                ),
                if (libre) Wrap(spacing: 10, children: [
                  for (final s in [PresenceStatus.present, PresenceStatus.absent, PresenceStatus.aVerifier])
                    OutlinedButton(onPressed: () => _noter(reste.first.id, s),
                      child: Text(s == PresenceStatus.present ? 'Présent' :
                          s == PresenceStatus.absent ? 'Absent' : 'À vérifier')),
                ]),
              ],
              Text(_info),
              Text(_sauve),
              if (_sale && _sauve.startsWith('Brouillon non'))
                TextButton(onPressed: _sauvegarder, child: const Text('Réessayer la sauvegarde')),
              if (reste.isEmpty && st.estDefinitif)
                FilledButton(onPressed: libre && !_sale ? _valider : null,
                    child: const Text('Valider définitivement l’appel')),
              if (_actif) const Text('Mettez en pause pour corriger une ligne.'),
              for (final e in traites.toList().reversed)
                ListTile(
                  title: Text(e.nomComplet),
                  subtitle: Text('${e.matricule} · ${st.statuts[e.id] == PresenceStatus.present
                      ? "Présent" : st.statuts[e.id] == PresenceStatus.absent ? "Absent" : "À vérifier"}'),
                  trailing: libre ? Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(tooltip: 'Présent', icon: const Icon(Icons.check),
                        onPressed: () => _noter(e.id, PresenceStatus.present)),
                    IconButton(tooltip: 'Absent', icon: const Icon(Icons.close),
                        onPressed: () => _noter(e.id, PresenceStatus.absent)),
                  ]) : null,
                ),
            ])),
      ),
    );
  }
}
