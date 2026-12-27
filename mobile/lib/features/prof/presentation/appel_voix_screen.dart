import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';
import '../application/appel_controller.dart';
import '../../../core/audio/enregistreur_vocal.dart';

class AppelVoixScreen extends ConsumerStatefulWidget {
  const AppelVoixScreen({super.key, required this.seanceId});

  final String seanceId;

  @override
  ConsumerState<AppelVoixScreen> createState() => _AppelVoixScreenState();
}

class _AppelVoixScreenState extends ConsumerState<AppelVoixScreen> {
  int _tour = 0;
  bool _analyse = false;
  bool _validation = false;
  String? _erreur;

  Future<void> _analyser(Uint8List audio) async {
    if (_analyse) {
      audio.fillRange(0, audio.length, 0);
      return;
    }
    setState(() {
      _analyse = true;
      _erreur = null;
    });
    try {
      final form = FormData()
        ..fields.add(MapEntry('seance_id', widget.seanceId))
        ..files.add(
          MapEntry(
            'audios',
            MultipartFile.fromBytes(
              audio,
              filename: 'appel_voix.m4a',
              contentType: DioMediaType('audio', 'mp4'),
            ),
          ),
        );
      final reponse = await ref
          .read(apiClientProvider)
          .postMultipart('/api/reconnaissance/voix', formData: form);
      if (reponse is! Map) throw StateError('Réponse vocale invalide.');
      final resultat = Reconnaissance.fromJson(
        Map<String, dynamic>.from(reponse),
      );
      ref
          .read(appelControllerProvider.notifier)
          .fusionnerResultatsVoix(resultat);
      _tour++;
    } on ApiException catch (e) {
      _erreur = '${e.message} Réessayez avec un nouvel enregistrement.';
    } catch (_) {
      _erreur =
          'Analyse impossible. L’enregistrement a été supprimé; réessayez.';
    } finally {
      audio.fillRange(0, audio.length, 0);
      if (mounted) setState(() => _analyse = false);
    }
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
    PresenceStatus.absent => 'Absent, marqué par le professeur',
    PresenceStatus.aVerifier => 'À vérifier',
    PresenceStatus.nonReconnu => 'Pas encore confirmé',
  };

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
            if (courant != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Étudiant ${_tour + 1} sur ${etudiants.length}'),
                      const SizedBox(height: 6),
                      Text(
                        '${courant.prenom} ${courant.nom}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Demandez à cet étudiant de prononcer une phrase courte, puis enregistrez un seul extrait.',
                      ),
                      const SizedBox(height: 12),
                      if (!_analyse)
                        EnregistreurVocal(onAudio: _analyser)
                      else
                        const LinearProgressIndicator(),
                      if (_erreur != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _erreur!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ] else
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Le tour de parole est terminé. Vérifiez chaque étudiant ci-dessous.',
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Text('Résultats cumulés · $_tour enregistrement(s)'),
            const SizedBox(height: 8),
            for (final etudiant in etudiants)
              Card(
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
                          Icons.record_voice_over,
                          color:
                              (appel.statuts[etudiant.id] ??
                                      PresenceStatus.nonReconnu) ==
                                  PresenceStatus.present
                              ? AppColors.palm
                              : AppColors.majorelle,
                        ),
                      ),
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
              onPressed: appel.estDefinitif && !_validation && !_analyse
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
