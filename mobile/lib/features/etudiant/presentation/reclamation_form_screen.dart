import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';
import '../application/etudiant_providers.dart';

class ReclamationFormScreen extends ConsumerStatefulWidget {
  const ReclamationFormScreen({super.key, required this.absenceId});

  final String absenceId;

  @override
  ConsumerState<ReclamationFormScreen> createState() =>
      _ReclamationFormScreenState();
}

class _ReclamationFormScreenState extends ConsumerState<ReclamationFormScreen> {
  static const _motifs = [
    (Icons.local_hospital_outlined, 'Maladie'),
    (Icons.person_off_outlined, 'Erreur de reconnaissance'),
    (Icons.directions_bus_outlined, 'Retard justifié'),
    (Icons.more_horiz_rounded, 'Autre'),
  ];

  String? _motif;
  bool _fichier = false;
  bool _envoi = false;
  bool _envoye = false;
  bool _tente = false;
  final _description = TextEditingController();

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    if (_envoi) return;
    setState(() => _tente = true);
    if (_motif == null || _description.text.trim().length < 5) {
      HapticFeedback.heavyImpact();
      return;
    }
    setState(() => _envoi = true);
    try {
      final repo = ref.read(etudiantRepositoryProvider);
      await repo.deposerReclamation(
        ReclamationCreate(
          absenceId: widget.absenceId,
          motifCode: const {
            'Maladie': 'maladie',
            'Erreur de reconnaissance': 'erreur_reconnaissance',
            'Retard justifié': 'retard_justifie',
            'Autre': 'autre',
          }[_motif]!,
          description: _description.text.trim(),
        ),
      );
      if (!mounted) return;
      ref.invalidate(mesAbsencesProvider);
      ref.invalidate(mesReclamationsProvider);
      ref.invalidate(mesNotificationsProvider);
      ref.invalidate(accueilEtudiantProvider);
    } catch (e) {
      if (!mounted) return;
      setState(() => _envoi = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Envoi impossible : $e')));
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _envoi = false;
      _envoye = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final asyncData = ref.watch(mesAbsencesProvider);
    if (asyncData.isLoading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (asyncData.hasError)
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => ref.invalidate(mesAbsencesProvider),
            child: const Text('Erreur de chargement — Réessayer'),
          ),
        ),
      );
    final list = asyncData.requireValue;
    final matches = list.where((x) => x.id == widget.absenceId);
    if (matches.isEmpty)
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Absence introuvable')),
      );
    final a = matches.first;

    return Scaffold(
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          child: _envoye ? _succes() : _formulaire(a),
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        child: _envoye
            ? PrimaryButton(
                label: 'Retour à mes absences',
                icon: Icons.arrow_back_rounded,
                onPressed: () => context.go('/etudiant/absences'),
              )
            : PrimaryButton(
                label: 'Envoyer la réclamation',
                icon: Icons.send_rounded,
                loading: _envoi,
                onPressed: _envoyer,
              ),
      ),
    );
  }

  Widget _formulaire(Absence a) {
    final motifErr = _tente && _motif == null;
    final descErr = _tente && _description.text.trim().length < 5;
    return Column(
      key: const ValueKey('form'),
      children: [
        AppTopBar(
          title: 'Nouvelle réclamation',
          subtitle: '${a.module} · ${dateCourte(a.debut)}',
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Text(
                'MOTIF',
                style: AppText.eyebrow(
                  color: motifErr ? AppColors.terracotta : AppColors.inkMuted,
                ),
              ),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.9,
                children: [
                  for (final m in _motifs)
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _motif = m.$2);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _motif == m.$2
                              ? AppColors.majorelle
                              : AppColors.paper,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _motif == m.$2
                                ? AppColors.majorelle
                                : (motifErr
                                      ? AppColors.terracotta
                                      : AppColors.line),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Icon(
                              m.$1,
                              size: 20,
                              color: _motif == m.$2
                                  ? AppColors.saffron
                                  : AppColors.majorelle,
                            ),
                            Text(
                              m.$2,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(
                                13,
                                weight: FontWeight.w700,
                                color: _motif == m.$2
                                    ? Colors.white
                                    : AppColors.ink,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              AppTextField(
                label: 'Explication',
                controller: _description,
                hint: 'Décrivez brièvement la situation…',
                maxLines: 4,
                errorText: descErr
                    ? 'Ajoutez quelques mots d\'explication'
                    : null,
                onChanged: (_) {
                  if (_tente) setState(() {});
                },
              ),
              const SizedBox(height: 20),
              Text('JUSTIFICATIF (OPTIONNEL)', style: AppText.eyebrow()),
              const SizedBox(height: 10),
              _fichier
                  ? Panel(
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppColors.terracottaSoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.picture_as_pdf_rounded,
                              color: AppColors.terracotta,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'certificat_medical.pdf',
                                  style: AppText.mono(
                                    12.5,
                                    color: AppColors.ink,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '248 Ko · prêt à l\'envoi',
                                  style: AppText.body(
                                    12,
                                    color: AppColors.palm,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => setState(() => _fichier = false),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    )
                  : GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Envoi de fichier non disponible actuellement',
                            ),
                          ),
                        );
                      },
                      child: CustomPaint(
                        painter: _DashedBorderPainter(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 26),
                          alignment: Alignment.center,
                          child: Column(
                            children: [
                              const Icon(
                                Icons.cloud_upload_outlined,
                                size: 30,
                                color: AppColors.majorelle,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Ajouter un fichier',
                                style: AppText.body(
                                  14,
                                  weight: FontWeight.w700,
                                  color: AppColors.majorelle,
                                ),
                              ),
                              Text(
                                'PDF ou image · 5 Mo max',
                                style: AppText.body(
                                  12,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _succes() {
    return Center(
      key: const ValueKey('ok'),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 800),
              curve: Curves.elasticOut,
              builder: (context, v, child) =>
                  Transform.scale(scale: v, child: child),
              child: Container(
                width: 110,
                height: 110,
                decoration: const BoxDecoration(
                  color: AppColors.majorelle,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.send_rounded,
                  color: AppColors.saffron,
                  size: 48,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Réclamation envoyée',
              style: AppText.display(28),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'L\'administration vous répondra sous 48 h ouvrées. Vous recevrez une notification.',
              style: AppText.body(15, color: AppColors.inkSoft, height: 1.45),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(20),
    );
    canvas.drawRRect(rrect, Paint()..color = AppColors.majorelleSoft.fade(0.5));
    final path = Path()..addRRect(rrect.deflate(1));
    final p = Paint()
      ..color = AppColors.majorelle.fade(0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 8), p);
        d += 14;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
