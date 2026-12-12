import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/api_models.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../application/admin_providers.dart';

/// Réglage des seuils de décision (section 6.4 du cahier des charges).
class ParametresScreen extends ConsumerStatefulWidget {
  const ParametresScreen({super.key});

  @override
  ConsumerState<ParametresScreen> createState() => _ParametresScreenState();
}

class _ParametresScreenState extends ConsumerState<ParametresScreen> {
  bool _voix = false;
  bool _fcm = true;

  /// Réglages en cours de modification (`null` tant que rien n'est chargé).
  Parametres? _brouillon;
  bool _enregistrement = false;

  static const double _min = 0.6;
  static const double _max = 1.4;
  static const double _ecart = 0.05;

  static bool _identiques(Parametres a, Parametres b) =>
      a.toJson().toString() == b.toJson().toString();

  void _setBas(Parametres p, double v) => setState(
    () => _brouillon = p.copyWith(
      seuilBas: v,
      seuilHaut: v + _ecart > p.seuilHaut ? v + _ecart : p.seuilHaut,
    ),
  );

  void _setHaut(Parametres p, double v) => setState(
    () => _brouillon = p.copyWith(
      seuilHaut: v,
      seuilBas: v - _ecart < p.seuilBas ? v - _ecart : p.seuilBas,
    ),
  );

  /// Remet les seuils visage aux valeurs de départ (0,90 / 1,10) ; les autres
  /// réglages du serveur sont conservés.
  void _reinitialiser(Parametres p) {
    const defaut = Parametres();
    setState(
      () => _brouillon = p.copyWith(
        seuilBas: defaut.seuilBas,
        seuilHaut: defaut.seuilHaut,
      ),
    );
  }

  Future<void> _enregistrer(Parametres p) async {
    final erreur = p.erreur;
    if (erreur != null) {
      showToast(context, erreur, icon: Icons.error_outline_rounded);
      return;
    }
    setState(() => _enregistrement = true);
    try {
      final enregistre = await ref
          .read(adminRepositoryProvider)
          .enregistrerParametres(p);
      ref.invalidate(parametresProvider);
      if (!mounted) return;
      setState(() => _brouillon = enregistre);
      showToast(context, 'Paramètres enregistrés');
    } on ApiException catch (e) {
      if (mounted) {
        showToast(context, e.message, icon: Icons.error_outline_rounded);
      }
    } finally {
      if (mounted) setState(() => _enregistrement = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final source = ref.watch(parametresProvider);
    final serveur = source.asData?.value;
    final s = _brouillon ?? serveur;

    if (s == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const AppTopBar(title: 'Paramètres IA'),
              Expanded(
                child: Center(
                  child: source.hasError
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              source.error is ApiException
                                  ? (source.error! as ApiException).message
                                  : 'Chargement impossible.',
                              textAlign: TextAlign.center,
                            ),
                            TextButton(
                              onPressed: () =>
                                  ref.invalidate(parametresProvider),
                              child: const Text('Réessayer'),
                            ),
                          ],
                        )
                      : const CircularProgressIndicator(),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final modifie = serveur == null || !_identiques(s, serveur);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Paramètres IA',
              subtitle: 'Seuils de décision FaceNet',
              trailing: TextButton(
                onPressed: _enregistrement ? null : () => _reinitialiser(s),
                child: const Text('Réinitialiser'),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Panel(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('DISTANCE EUCLIDIENNE', style: AppText.eyebrow()),
                        const SizedBox(height: 14),
                        _ZoneBar(
                          bas: s.seuilBas,
                          haut: s.seuilHaut,
                          min: _min,
                          max: _max,
                        ),
                        const SizedBox(height: 22),
                        _SliderRow(
                          label: 'Seuil bas',
                          hint: 'En dessous : présent proposé',
                          value: s.seuilBas,
                          color: AppColors.palm,
                          min: _min,
                          max: _max - _ecart,
                          onChanged: (v) => _setBas(s, v),
                        ),
                        const SizedBox(height: 10),
                        _SliderRow(
                          label: 'Seuil haut',
                          hint: 'Au-dessus : non reconnu',
                          value: s.seuilHaut,
                          color: AppColors.slate,
                          min: _min + _ecart,
                          max: _max,
                          onChanged: (v) => _setHaut(s, v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const Key('parametres-enregistrer'),
                    onPressed: modifie && !_enregistrement
                        ? () => _enregistrer(s)
                        : null,
                    icon: _enregistrement
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_rounded),
                    label: Text(modifie ? 'Enregistrer' : 'Enregistré'),
                  ),
                  const SizedBox(height: 12),
                  const InfoBanner(
                    icon: Icons.science_outlined,
                    color: AppColors.saffronDark,
                    background: AppColors.saffronSoft,
                    text: 'Les valeurs 0,90 et 1,10 sont des points de départ. Elles doivent être calibrées sur un jeu de test annoté (précision, rappel, faux positifs).',
                  ),
                  const SectionTitle('Fonctionnalités'),
                  Panel(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        _SwitchRow(
                          icon: Icons.auto_delete_outlined,
                          title: 'Suppression des photos',
                          subtitle: 'Après chaque analyse (obligatoire)',
                          value: true,
                          locked: true,
                          onChanged: (_) {},
                        ),
                        const Divider(height: 1, indent: 62),
                        _SwitchRow(
                          icon: Icons.notifications_active_outlined,
                          title: 'Notifications FCM',
                          subtitle: 'Absences et réponses aux réclamations',
                          value: _fcm,
                          onChanged: (v) => setState(() => _fcm = v),
                        ),
                        const Divider(height: 1, indent: 62),
                        _SwitchRow(
                          icon: Icons.graphic_eq_rounded,
                          title: 'Vérification vocale (bêta)',
                          subtitle: 'ECAPA-TDNN · similarité cosinus',
                          value: _voix,
                          onChanged: (v) => setState(() => _voix = v),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoneBar extends StatelessWidget {
  const _ZoneBar({
    required this.bas,
    required this.haut,
    required this.min,
    required this.max,
  });

  final double bas;
  final double haut;
  final double min;
  final double max;

  @override
  Widget build(BuildContext context) {
    final span = max - min;
    final a = ((bas - min) / span * 1000).round().clamp(1, 998);
    final b = ((haut - bas) / span * 1000).round().clamp(1, 998);
    final c = (1000 - a - b).clamp(1, 998);
    Widget zone(int flex, Color color, String label) => Expanded(
      flex: flex,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 14,
            color: color,
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: AppText.body(10.5, weight: FontWeight.w700, color: color),
            maxLines: 1,
            overflow: TextOverflow.clip,
          ),
        ],
      ),
    );
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              zone(a.toInt(), AppColors.palm, 'Présent'),
              zone(b.toInt(), AppColors.saffron, 'À vérifier'),
              zone(c.toInt(), AppColors.slate, 'Non reconnu'),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text(min.toStringAsFixed(1), style: AppText.mono(10.5)),
            const Spacer(),
            Text(max.toStringAsFixed(1), style: AppText.mono(10.5)),
          ],
        ),
      ],
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.hint,
    required this.value,
    required this.color,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final double value;
  final Color color;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppText.body(15, weight: FontWeight.w700)),
                  Text(hint, style: AppText.body(12, color: AppColors.inkSoft)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                value.toStringAsFixed(2),
                style: AppText.mono(
                  14,
                  color: AppColors.saffron,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          divisions: ((max - min) / 0.01).round(),
          activeColor: color,
          inactiveColor: AppColors.line,
          onChanged: (v) => onChanged(double.parse(v.toStringAsFixed(2))),
        ),
      ],
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.locked = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final bool locked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.sand,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: AppColors.ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.body(14.5, weight: FontWeight.w700)),
                Text(
                  subtitle,
                  style: AppText.body(12, color: AppColors.inkSoft),
                ),
              ],
            ),
          ),
          if (locked)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Icon(
                Icons.lock_rounded,
                size: 18,
                color: AppColors.inkMuted,
              ),
            )
          else
            Switch(
              value: value,
              activeTrackColor: AppColors.majorelle,
              onChanged: onChanged,
            ),
        ],
      ),
    );
  }
}
