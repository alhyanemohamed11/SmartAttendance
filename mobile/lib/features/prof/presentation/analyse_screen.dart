import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/classroom_painter.dart';
import '../../../core/widgets/common.dart';
import '../application/appel_controller.dart';
import '../application/prof_providers.dart';

/// Écran signature : visualise le pipeline IA décrit dans le cahier des charges
/// (OpenCV → MTCNN → FaceNet → distance euclidienne).
class AnalyseScreen extends ConsumerStatefulWidget {
  const AnalyseScreen({super.key, required this.seanceId});

  final String seanceId;

  @override
  ConsumerState<AnalyseScreen> createState() => _AnalyseScreenState();
}

class _AnalyseScreenState extends ConsumerState<AnalyseScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4600),
  );
  List<FaceMatch>? _resultats;
  bool _termine = false;

  /// Indices (dans l'ordre des visages dessinés) proposés « à vérifier ».
  static const Set<int> _verif = {4, 11, 17};
  static const List<double> _seuils = [0.18, 0.56, 0.8, 1.0];

  @override
  void initState() {
    super.initState();
    final photos = ref.read(appelControllerProvider).photos;
    ref.read(profRepositoryProvider).analyserPhotos(photos).then((r) {
      if (mounted) _resultats = r;
    });
    _c.addStatusListener((status) {
      if (status == AnimationStatus.completed) _terminer();
    });
    _c.forward();
  }

  Future<void> _terminer() async {
    final r =
        _resultats ?? await ref.read(profRepositoryProvider).analyserPhotos(1);
    if (!mounted) return;
    ref.read(appelControllerProvider.notifier).appliquerAnalyse(r);
    HapticFeedback.heavyImpact();
    setState(() => _termine = true);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    context.pushReplacement('/prof/appel/${widget.seanceId}/resultats');
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(appelControllerProvider);
    final nbPhotos = st.photos == 0 ? 1 : st.photos;
    final total = st.total == 0 ? 24 : st.total;
    final faces = ClassroomPainter.faceCount;

    final steps = [
      (
        'Décodage des images',
        'OpenCV · $nbPhotos photo${nbPhotos > 1 ? 's' : ''} · JPEG 1600 px',
      ),
      ('Détection des visages', 'MTCNN · $faces visages alignés'),
      (
        'Extraction des embeddings',
        'FaceNet (InceptionResnetV1) · 512 valeurs',
      ),
      (
        'Comparaison au groupe',
        'Distance euclidienne · ${st.seance?.groupe ?? ''} ($total)',
      ),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final v = _c.value;
              final scan = (v / 0.56).clamp(0.0, 1.0).toDouble();
              final detectes = (faces * scan).floor();
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  Row(
                    children: [
                      Text(
                        'ANALYSE IA',
                        style: AppText.eyebrow(color: AppColors.majorelle),
                      ),
                      const Spacer(),
                      Text(
                        '${(v * 100).round()}%',
                        style: AppText.mono(
                          13,
                          color: AppColors.ink,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _termine ? 'Analyse terminée' : 'Analyse en cours…',
                    style: AppText.display(30),
                  ),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CustomPaint(painter: ClassroomPainter()),
                          CustomPaint(
                            painter: DetectionOverlayPainter(
                              scan: scan,
                              showScanLine: scan < 1,
                              verifyIndices: _verif,
                            ),
                          ),
                          Positioned(
                            left: 12,
                            bottom: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.fade(0.6),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.center_focus_strong_rounded,
                                    size: 15,
                                    color: AppColors.palmBright,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '$detectes visages détectés',
                                    style: AppText.mono(
                                      12,
                                      color: Colors.white,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SlimProgress(value: v, height: 6),
                  const SizedBox(height: 18),
                  for (var i = 0; i < steps.length; i++)
                    _StepRow(
                      title: steps[i].$1,
                      detail: steps[i].$2,
                      etat: v >= _seuils[i]
                          ? _Etat.fait
                          : (i == 0 || v >= _seuils[i - 1]
                                ? _Etat.enCours
                                : _Etat.attente),
                      dernier: i == steps.length - 1,
                    ),
                  const SizedBox(height: 10),
                  const InfoBanner(
                    icon: Icons.lock_clock_outlined,
                    text: 'Les photos ne quittent le serveur qu\'en mémoire et sont supprimées après traitement. Seuls les embeddings du groupe sont comparés.',
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

enum _Etat { attente, enCours, fait }

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.title,
    required this.detail,
    required this.etat,
    required this.dernier,
  });

  final String title;
  final String detail;
  final _Etat etat;
  final bool dernier;

  @override
  Widget build(BuildContext context) {
    final color = switch (etat) {
      _Etat.fait => AppColors.palm,
      _Etat.enCours => AppColors.majorelle,
      _Etat.attente => AppColors.inkMuted,
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: etat == _Etat.fait
                        ? AppColors.palm
                        : AppColors.paper,
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 2),
                  ),
                  child: switch (etat) {
                    _Etat.fait => const Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                    _Etat.enCours => const Padding(
                      padding: EdgeInsets.all(5),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.majorelle,
                      ),
                    ),
                    _Etat.attente => const SizedBox.shrink(),
                  },
                ),
                if (!dernier)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: etat == _Etat.fait
                          ? AppColors.palm.fade(0.5)
                          : AppColors.line,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18, top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppText.body(
                      15,
                      weight: FontWeight.w700,
                      color: etat == _Etat.attente
                          ? AppColors.inkMuted
                          : AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    style: AppText.mono(
                      11.5,
                      color: etat == _Etat.attente
                          ? AppColors.inkMuted
                          : AppColors.inkSoft,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
