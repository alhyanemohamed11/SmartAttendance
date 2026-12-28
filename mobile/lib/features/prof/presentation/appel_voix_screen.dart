import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

class _AppelVoixScreenState extends ConsumerState<AppelVoixScreen> {
  static const _dictee = MethodChannel('smartattendance/dictee');
  int _index = 0;
  bool _busy = false;
  String _message = '';
  final _textes = <String, String>{};

  void _marquer(String id, PresenceStatus statut, {String? texte}) {
    final ctrl = ref.read(appelControllerProvider.notifier);
    if (ref.read(appelControllerProvider).seance?.id != widget.seanceId ||
        _index >= ctrl.etudiants.length || ctrl.etudiants[_index].id != id) {
      return;
    }
    ctrl.marquer(id, statut);
    setState(() {
      if (texte == null) {
        _textes.remove(id);
      } else {
        _textes[id] = texte;
      }
      _message = '';
      _index++;
    });
  }

  Future<void> _ecouter(String id) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      final texte = (await _dictee.invokeMethod<String>('ecouter'))?.trim() ?? '';
      if (!mounted) return;
      if (reponsePresence(texte)) {
        _marquer(id, PresenceStatus.present, texte: texte);
      } else if (reponseAbsence(texte)) {
        _marquer(id, PresenceStatus.absent, texte: texte);
      } else if (texte.isEmpty) {
        _marquer(id, PresenceStatus.absent, texte: 'aucune réponse');
      } else {
        _message =
            '« $texte » — réponse à vérifier. Réessayez ou choisissez manuellement.';
      }
    } on PlatformException catch (e) {
      _message = e.message ?? 'Dictée indisponible. Utilisez les boutons manuels.';
    } on MissingPluginException {
      _message = 'Dictée disponible sur Android. Utilisez les boutons manuels.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _valider() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(appelControllerProvider.notifier).validerAppel();
      if (mounted) context.go('/prof/appel/${widget.seanceId}/confirmation');
    } catch (_) {
      _message = 'Validation impossible. Vérifiez la connexion et la séance.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appel = ref.watch(appelControllerProvider);
    final liste = ref.read(appelControllerProvider.notifier).etudiants;
    final actif = _index < liste.length ? liste[_index] : null;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Appel vocal')),
        body: liste.isEmpty || appel.seance?.id != widget.seanceId
            ? const Center(child: Text('Aucune liste chargée pour cette séance.'))
            : SafeArea(child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  LinearProgressIndicator(value: _index / liste.length),
                  const SizedBox(height: 12),
                  Text('${appel.presents} présent(s) · ${appel.absents} absent(s)'),
                  if (actif != null) ...[
                    const SizedBox(height: 18),
                    Text('Étudiant ${_index + 1} sur ${liste.length}'),
                    Text(actif.nomComplet, style: Theme.of(context).textTheme.headlineSmall),
                    Text(actif.matricule),
                    const SizedBox(height: 12),
                    const Text(
                      'Appelez ce nom, puis touchez Écouter : « Présent » marque présent, « Absent » ou aucune réponse marque absent.',
                    ),
                    FilledButton.icon(
                      icon: const Icon(Icons.mic),
                      label: const Text('Écouter la réponse'),
                      onPressed: _busy ? null : () => _ecouter(actif.id),
                    ),
                    Wrap(spacing: 12, children: [
                      OutlinedButton(
                        onPressed: _busy ? null : () => _marquer(actif.id, PresenceStatus.present),
                        child: const Text('Présent'),
                      ),
                      OutlinedButton(
                        onPressed: _busy ? null : () => _marquer(actif.id, PresenceStatus.absent),
                        child: const Text('Absent'),
                      ),
                    ]),
                  ] else ...[
                    const Text('Relisez la liste avant de valider définitivement.'),
                    FilledButton(
                      onPressed: _busy || !appel.estDefinitif ? null : _valider,
                      child: const Text('Valider l’appel'),
                    ),
                  ],
                  if (_message.isNotEmpty) Text(_message, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  const Divider(),
                  for (int i = _index - 1; i >= 0; i--)
                    ListTile(
                      title: Text('${i + 1}. ${liste[i].nomComplet}'),
                      subtitle: Text(() {
                        final estPresent =
                            appel.statuts[liste[i].id] == PresenceStatus.present;
                        final etiquette = estPresent ? 'Présent' : 'Absent';
                        final detail = _textes[liste[i].id];
                        if (detail == null) return '$etiquette · manuel';
                        if (detail == 'aucune réponse') {
                          return '$etiquette · aucune réponse (silence)';
                        }
                        return '$etiquette · « $detail »';
                      }()),
                      trailing: IconButton(
                        tooltip: 'Corriger le statut',
                        icon: const Icon(Icons.swap_horiz),
                        onPressed: _busy ? null : () {
                          ref.read(appelControllerProvider.notifier).basculer(liste[i].id);
                          setState(() => _textes.remove(liste[i].id));
                        },
                      ),
                    ),
                ],
              )),
      ),
    );
  }
}
