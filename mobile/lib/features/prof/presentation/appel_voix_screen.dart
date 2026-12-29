import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:record/record.dart';

import '../../../core/audio/segmentateur_vocal.dart';
import '../../../core/models/models.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../application/appel_controller.dart';

bool reponsePresence(String texte) {
  final mot = texte
      .trim()
      .toLowerCase()
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp(r'[.!,…\s]+$'), '');
  return const {'present', 'presente', 'presence'}.contains(mot);
}

bool reponseAbsence(String texte) {
  final mot = texte
      .trim()
      .toLowerCase()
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

  List<Etudiant> _restants(AppelState st) => _liste
      .where((e) => st.statuts[e.id] == PresenceStatus.nonReconnu)
      .toList();

  bool _valide(int v) =>
      mounted &&
      v == _version &&
      _actif &&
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
      if (!mounted ||
          r != _revision ||
          ref.read(appelControllerProvider).seance?.id != widget.seanceId) {
        return;
      }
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
    HapticFeedback.lightImpact();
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
      'audio': MultipartFile.fromBytes(
        wav,
        filename: 'segment.wav',
        contentType: DioMediaType('audio', 'wav'),
      ),
    });
    final brut = await ref
        .read(apiClientProvider)
        .postMultipart(
          '/api/appel-continu/transcrire',
          formData: form,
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
    if ((_nomEntendu == id || (nom == '' && _nomEntendu == null)) &&
        (rep == 'present' || rep == 'absent')) {
      setState(() => _info = 'Entendu · $texte');
      _noter(
        id,
        rep == 'present' ? PresenceStatus.present : PresenceStatus.absent,
      );
    } else if (nom == 'actuel' || nom == 'suivant') {
      setState(() => _info = 'Nom reconnu · $texte. Réponse attendue.');
    } else {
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
        if (_valide(v)) {
          await _pause(
            'Erreur de transcription. Vérifiez le serveur et reprenez.',
          );
        }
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
        if (mounted) {
          setState(() => _info = 'Autorisez le microphone dans les réglages.');
        }
        return;
      }
      if (!mounted || v != _version) return;
      final segmentateur = SegmentateurVocal(
        minimumTrames: 6,
        silenceFin: 22,
        contexteCapture: () => const ContexteSegmentVocal(
          etudiantAttenduId: null,
          etudiantsDejaReconnus: [],
        ),
        onSegment: (wav, _) => _ajouter(wav, v),
      );
      final stream = await micro.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );
      if (!mounted || v != _version) return;
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused) {
        await _micro?.stop();
        return;
      }
      setState(() {
        _actif = true;
        _info =
            'Micro ouvert. Appelez le nom affiché ou dites « Présent / Absent ».';
      });
      _flux = stream.listen(
        segmentateur.ajouter,
        onError: (Object e) {
          if (_valide(v)) {
            unawaited(_pause('Erreur micro. Reprenez au nom affiché.'));
          }
        },
        onDone: () {
          if (_valide(v)) {
            unawaited(_pause('Micro arrêté. Vérifiez la dernière réponse.'));
          }
        },
      );
    } catch (_) {
      if (mounted) {
        await _pause('Micro indisponible. Vérifiez les autorisations.');
      }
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

  void _reinitialiser() {
    if (_actif || _occupe) return;
    HapticFeedback.mediumImpact();
    _silence?.cancel();
    _nomEntendu = null;
    _ctrl.reinitialiserAppelVoix();
    setState(() {
      _info = 'Appel réinitialisé. Appelez le nom complet affiché.';
    });
    _sauvegarder();
  }

  Future<void> _valider() async {
    if (_actif || _occupe) return;
    setState(() => _occupe = true);
    try {
      await _ctrl.validerAppel();
      if (mounted) context.go('/prof/appel/${widget.seanceId}/confirmation');
    } catch (_) {
      setState(
        () => _info = 'Validation impossible. Vérifiez la connexion et la séance.',
      );
    } finally {
      if (mounted) setState(() => _occupe = false);
    }
  }

  String _initiales(Etudiant e) {
    final parts = e.nomComplet
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(appelControllerProvider);
    final hasListe = _liste.isNotEmpty && st.seance?.id == widget.seanceId;
    final reste = hasListe ? _restants(st) : const <Etudiant>[];
    final libre = !_actif && !_occupe;
    final traites = hasListe
        ? _liste
              .where((e) => st.statuts[e.id] != PresenceStatus.nonReconnu)
              .toList()
        : const <Etudiant>[];
    final progress = hasListe ? 1 - reste.length / _liste.length : 0.0;
    final seance = st.seance;

    return PopScope(
      canPop: libre && (!_sale || _sauve.startsWith('Brouillon non')),
      child: Scaffold(
        backgroundColor: AppColors.sand,
        body: SafeArea(
          child: Column(
            children: [
              AppTopBar(
                title: 'Appel vocal',
                subtitle: seance != null
                    ? '${seance.module} · ${seance.groupe}'
                    : 'Suivi en temps réel',
                trailing: hasListe && libre && traites.isNotEmpty
                    ? RoundIconButton(
                        icon: Icons.refresh_rounded,
                        onTap: _reinitialiser,
                        foreground: AppColors.majorelle,
                      )
                    : null,
              ),
              Expanded(
                child: !hasListe
                    ? Center(
                        child: Text(
                          'Aucune liste chargée pour cette séance.',
                          style: AppText.body(14, color: AppColors.inkSoft),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
                        children: [
                          // 1. Compteurs temps réel (Présents / Absents / À vérifier)
                          Row(
                            children: [
                              Expanded(
                                child: _StatTile(
                                  label: 'Présents',
                                  count: st.presents,
                                  bg: AppColors.palmSoft,
                                  fg: AppColors.palm,
                                  icon: Icons.check_circle_rounded,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _StatTile(
                                  label: 'Absents',
                                  count: st.absents,
                                  bg: AppColors.terracottaSoft,
                                  fg: AppColors.terracotta,
                                  icon: Icons.cancel_rounded,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _StatTile(
                                  label: 'À vérifier',
                                  count: st.aVerifier,
                                  bg: AppColors.saffronSoft,
                                  fg: AppColors.saffronDark,
                                  icon: Icons.help_rounded,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // 2. Barre de progression + état de sauvegarde
                          Row(
                            children: [
                              Text(
                                '${traites.length} / ${_liste.length} traités',
                                style: AppText.mono(
                                  12,
                                  color: AppColors.inkSoft,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              if (_sauve.isNotEmpty)
                                _DraftPill(
                                  label: _sauve,
                                  error: _sauve.startsWith('Brouillon non'),
                                  saving: _sauve == 'Sauvegarde…',
                                  onRetry: _sauve.startsWith('Brouillon non')
                                      ? _sauvegarder
                                      : null,
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 7,
                              backgroundColor: AppColors.line,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                reste.isEmpty
                                    ? AppColors.palm
                                    : AppColors.majorelle,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 3. Carte de l'étudiant actif (spotlight)
                          if (reste.isNotEmpty) ...[
                            _ActiveStudentCard(
                              etudiant: reste.first,
                              initiales: _initiales(reste.first),
                              position: traites.length + 1,
                              total: _liste.length,
                              suivant: reste.length > 1
                                  ? reste[1].nomComplet
                                  : null,
                              actif: _actif,
                              occupe: _occupe,
                              attente: _attente,
                              nomEntendu: _nomEntendu != null,
                              onToggleMic: _occupe
                                  ? null
                                  : () {
                                      if (_actif) {
                                        unawaited(
                                          _pause(
                                            'Pause. Les réponses en attente sont annulées.',
                                          ),
                                        );
                                      } else {
                                        unawaited(_commencer());
                                      }
                                    },
                              onQuickMark: libre
                                  ? (s) => _noter(reste.first.id, s)
                                  : null,
                            ),
                            const SizedBox(height: 12),
                          ] else ...[
                            // Bannière de fin d'appel
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: st.estDefinitif
                                    ? AppColors.palmSoft
                                    : AppColors.saffronSoft,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: st.estDefinitif
                                      ? AppColors.palm.fade(0.3)
                                      : AppColors.saffron.fade(0.4),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    st.estDefinitif
                                        ? Icons.verified_rounded
                                        : Icons.pending_actions_rounded,
                                    color: st.estDefinitif
                                        ? AppColors.palm
                                        : AppColors.saffronDark,
                                    size: 28,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          st.estDefinitif
                                              ? 'Appel complet !'
                                              : 'Cas à vérifier restants',
                                          style: AppText.display(
                                            18,
                                            color: st.estDefinitif
                                                ? AppColors.palm
                                                : AppColors.saffronDark,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          st.estDefinitif
                                              ? 'Relisez la liste ci-dessous puis validez définitivement.'
                                              : 'Tranchez les lignes « À vérifier » avant de valider.',
                                          style: AppText.body(
                                            12.5,
                                            color: AppColors.inkSoft,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // 4. Bandeau retour temps réel Whisper
                          _FeedbackStrip(info: _info, actif: _actif),
                          const SizedBox(height: 18),

                          // 5. Liste temps réel des présences et absences
                          if (traites.isNotEmpty) ...[
                            Row(
                              children: [
                                Text(
                                  'SUIVI EN TEMPS RÉEL',
                                  style: AppText.eyebrow(
                                    color: AppColors.inkSoft,
                                  ),
                                ),
                                const Spacer(),
                                if (_actif)
                                  Text(
                                    'Mettez en pause pour corriger',
                                    style: AppText.body(
                                      11.5,
                                      color: AppColors.inkMuted,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            for (final e in traites.reversed)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _StudentResultCard(
                                  etudiant: e,
                                  initiales: _initiales(e),
                                  statut: st.statuts[e.id]!,
                                  editable: libre,
                                  onMark: (s) => _noter(e.id, s),
                                ),
                              ),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: hasListe && (reste.isEmpty || (libre && traites.isNotEmpty))
            ? BottomActionBar(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (reste.isEmpty && st.estDefinitif) ...[
                      PrimaryButton(
                        label: 'Valider définitivement l’appel',
                        icon: Icons.check_circle_rounded,
                        color: AppColors.palm,
                        loading: _occupe,
                        onPressed: libre ? _valider : null,
                      ),
                      if (libre && traites.isNotEmpty)
                        const SizedBox(height: 8),
                    ],
                    if (libre && traites.isNotEmpty)
                      SecondaryButton(
                        label: 'Réinitialiser l’appel',
                        icon: Icons.refresh_rounded,
                        color: AppColors.majorelle,
                        onPressed: _reinitialiser,
                      ),
                  ],
                ),
              )
            : null,
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.count,
    required this.bg,
    required this.fg,
    required this.icon,
  });

  final String label;
  final int count;
  final Color bg;
  final Color fg;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: fg.fade(0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  style: AppText.body(11.5, color: fg, weight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('$count', style: AppText.display(24, color: fg)),
        ],
      ),
    );
  }
}

class _DraftPill extends StatelessWidget {
  const _DraftPill({
    required this.label,
    required this.error,
    required this.saving,
    this.onRetry,
  });

  final String label;
  final bool error;
  final bool saving;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final bg = error
        ? AppColors.terracottaSoft
        : saving
        ? AppColors.majorelleSoft
        : AppColors.palmSoft;
    final fg = error
        ? AppColors.terracotta
        : saving
        ? AppColors.majorelle
        : AppColors.palm;
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            error
                ? Icons.error_outline_rounded
                : saving
                ? Icons.sync_rounded
                : Icons.cloud_done_rounded,
            size: 13,
            color: fg,
          ),
          const SizedBox(width: 5),
          Text(
            error ? 'Réessayer sauvegarde' : label,
            style: AppText.body(11, color: fg, weight: FontWeight.w700),
          ),
        ],
      ),
    );
    return onRetry == null ? pill : GestureDetector(onTap: onRetry, child: pill);
  }
}

class _ActiveStudentCard extends StatelessWidget {
  const _ActiveStudentCard({
    required this.etudiant,
    required this.initiales,
    required this.position,
    required this.total,
    required this.suivant,
    required this.actif,
    required this.occupe,
    required this.attente,
    required this.nomEntendu,
    required this.onToggleMic,
    required this.onQuickMark,
  });

  final Etudiant etudiant;
  final String initiales;
  final int position;
  final int total;
  final String? suivant;
  final bool actif;
  final bool occupe;
  final int attente;
  final bool nomEntendu;
  final VoidCallback? onToggleMic;
  final ValueChanged<PresenceStatus>? onQuickMark;

  @override
  Widget build(BuildContext context) {
    final avatarBg =
        AppColors.avatarPalette[etudiant.avatarIndex %
            AppColors.avatarPalette.length];
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: actif ? AppColors.majorelle : AppColors.paper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: actif ? AppColors.majorelle : AppColors.line,
          width: 1.4,
        ),
        boxShadow: actif
            ? [
                BoxShadow(
                  color: AppColors.majorelle.fade(0.28),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ]
            : const [],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: actif
                      ? Colors.white.fade(0.16)
                      : AppColors.majorelleSoft,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: actif
                            ? AppColors.palmBright
                            : AppColors.majorelle,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      actif
                          ? (nomEntendu ? 'RÉPONSE ATTENDUE' : 'ÉCOUTE LIVE')
                          : 'PRÊT À APPELER',
                      style: AppText.mono(
                        10.5,
                        color: actif ? Colors.white : AppColors.majorelle,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                '#$position / $total',
                style: AppText.mono(
                  12,
                  color: actif ? Colors.white70 : AppColors.inkMuted,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: avatarBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(
                  initiales,
                  style: AppText.display(18, color: AppColors.ink),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      etudiant.nomComplet,
                      style: AppText.display(
                        23,
                        color: actif ? Colors.white : AppColors.ink,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      etudiant.matricule,
                      style: AppText.mono(
                        12.5,
                        color: actif ? Colors.white70 : AppColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (suivant != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: actif ? Colors.white.fade(0.10) : AppColors.sand,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 14,
                    color: actif ? Colors.white70 : AppColors.inkMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Ensuite · $suivant',
                      style: AppText.body(
                        12.5,
                        color: actif ? Colors.white70 : AppColors.inkSoft,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: onToggleMic,
              style: FilledButton.styleFrom(
                backgroundColor: actif
                    ? AppColors.saffron
                    : AppColors.majorelle,
                foregroundColor: actif ? AppColors.ink : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: Icon(
                actif ? Icons.pause_rounded : Icons.mic_rounded,
                size: 22,
              ),
              label: Text(
                actif
                    ? (attente > 0
                          ? 'Pause · $attente analyse en cours'
                          : 'Pause')
                    : 'Commencer / reprendre l’écoute',
                style: AppText.body(
                  14.5,
                  color: actif ? AppColors.ink : Colors.white,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (onQuickMark != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _QuickStatusBtn(
                    label: 'Présent',
                    icon: Icons.check_rounded,
                    bg: AppColors.palmSoft,
                    fg: AppColors.palm,
                    onTap: () => onQuickMark!(PresenceStatus.present),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickStatusBtn(
                    label: 'Absent',
                    icon: Icons.close_rounded,
                    bg: AppColors.terracottaSoft,
                    fg: AppColors.terracotta,
                    onTap: () => onQuickMark!(PresenceStatus.absent),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickStatusBtn(
                    label: 'Vérifier',
                    icon: Icons.help_outline_rounded,
                    bg: AppColors.saffronSoft,
                    fg: AppColors.saffronDark,
                    onTap: () => onQuickMark!(PresenceStatus.aVerifier),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickStatusBtn extends StatelessWidget {
  const _QuickStatusBtn({
    required this.label,
    required this.icon,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  style: AppText.body(12.5, color: fg, weight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedbackStrip extends StatelessWidget {
  const _FeedbackStrip({required this.info, required this.actif});

  final String info;
  final bool actif;

  @override
  Widget build(BuildContext context) {
    final isHeard = info.startsWith('Entendu') || info.startsWith('Nom reconnu');
    final isError =
        info.startsWith('Erreur') ||
        info.startsWith('Validation impossible') ||
        info.startsWith('Micro indisponible');
    final bg = isError
        ? AppColors.terracottaSoft
        : isHeard
        ? AppColors.palmSoft
        : AppColors.paper;
    final fg = isError
        ? AppColors.terracotta
        : isHeard
        ? AppColors.palm
        : AppColors.inkSoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isError || isHeard ? fg.fade(0.25) : AppColors.line,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isError
                ? Icons.warning_amber_rounded
                : isHeard
                ? Icons.graphic_eq_rounded
                : actif
                ? Icons.hearing_rounded
                : Icons.info_outline_rounded,
            size: 18,
            color: fg,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              info,
              style: AppText.body(
                13,
                color: isError || isHeard ? fg : AppColors.ink,
                weight: isHeard || isError ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StudentResultCard extends StatelessWidget {
  const _StudentResultCard({
    required this.etudiant,
    required this.initiales,
    required this.statut,
    required this.editable,
    required this.onMark,
  });

  final Etudiant etudiant;
  final String initiales;
  final PresenceStatus statut;
  final bool editable;
  final ValueChanged<PresenceStatus> onMark;

  @override
  Widget build(BuildContext context) {
    final isPresent = statut == PresenceStatus.present;
    final isAbsent = statut == PresenceStatus.absent;
    final badgeBg = isPresent
        ? AppColors.palmSoft
        : isAbsent
        ? AppColors.terracottaSoft
        : AppColors.saffronSoft;
    final badgeFg = isPresent
        ? AppColors.palm
        : isAbsent
        ? AppColors.terracotta
        : AppColors.saffronDark;
    final badgeLabel = isPresent
        ? 'Présent'
        : isAbsent
        ? 'Absent'
        : 'À vérifier';
    final avatarBg =
        AppColors.avatarPalette[etudiant.avatarIndex %
            AppColors.avatarPalette.length];

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: badgeFg.fade(0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: avatarBg,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(
              initiales,
              style: AppText.body(
                13.5,
                color: AppColors.ink,
                weight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  etudiant.nomComplet,
                  style: AppText.body(14.5, weight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Text(
                      etudiant.matricule,
                      style: AppText.mono(11.5, color: AppColors.inkMuted),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        badgeLabel,
                        style: AppText.body(
                          11,
                          color: badgeFg,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (editable) ...[
            const SizedBox(width: 6),
            _StatusToggleIcon(
              icon: Icons.check_rounded,
              active: isPresent,
              activeBg: AppColors.palm,
              inactiveBg: AppColors.palmSoft,
              inactiveFg: AppColors.palm,
              tooltip: 'Marquer présent',
              onTap: () => onMark(PresenceStatus.present),
            ),
            const SizedBox(width: 6),
            _StatusToggleIcon(
              icon: Icons.close_rounded,
              active: isAbsent,
              activeBg: AppColors.terracotta,
              inactiveBg: AppColors.terracottaSoft,
              inactiveFg: AppColors.terracotta,
              tooltip: 'Marquer absent',
              onTap: () => onMark(PresenceStatus.absent),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusToggleIcon extends StatelessWidget {
  const _StatusToggleIcon({
    required this.icon,
    required this.active,
    required this.activeBg,
    required this.inactiveBg,
    required this.inactiveFg,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final Color activeBg;
  final Color inactiveBg;
  final Color inactiveFg;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? activeBg : inactiveBg,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(
              icon,
              size: 18,
              color: active ? Colors.white : inactiveFg,
            ),
          ),
        ),
      ),
    );
  }
}
