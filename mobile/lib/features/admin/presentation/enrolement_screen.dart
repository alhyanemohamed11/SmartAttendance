import 'package:flutter/material.dart';

import '../../../core/camera/f9_camera.dart';

import '../../../core/config/app_config.dart';
import '../../../core/camera/f9_capture_screen.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/mock/mock_data.dart';
import '../../../core/models/api_models.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';

import '../../../core/widgets/common.dart';
import '../application/admin_providers.dart';

/// Enrôlement facial en 3 étapes : consentement → capture → vérification.
class EnrolementScreen extends ConsumerStatefulWidget {
  const EnrolementScreen({super.key, required this.etudiantId});

  final String etudiantId;

  @override
  ConsumerState<EnrolementScreen> createState() => _EnrolementScreenState();
}

class _EnrolementScreenState extends ConsumerState<EnrolementScreen>
    with SingleTickerProviderStateMixin {
  int _etape = 0;
  bool _consentement = false;
  bool _simulerDeuxVisages = false;

  late final AnimationController _verif = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  static const _checks = [
    ('Image décodée', 'OpenCV · 1280×960'),
    ('Visage unique détecté', 'MTCNN · 1 visage, confiance 0.99'),
    ('Visage aligné', 'Repères yeux / nez / bouche'),
    ('Embedding généré', 'FaceNet · 512 valeurs float32'),
    ('Chiffré et enregistré', 'AES-256 · clé hors base de données'),
  ];

  @override
  void dispose() {
    _verif.dispose();
    super.dispose();
  }

  final _cameraKey = GlobalKey<F9CameraState>();

  void _capturer() {
    _cameraKey.currentState?.capture();
  }

  void _photoCapturee() {
    if (!mounted || _etape != 1) return;
    HapticFeedback.heavyImpact();
    setState(() => _etape = 2);
    _verif.forward(from: 0);
  }

  /// Mode réel : appelé seulement après la confirmation du backend
  /// (référence relue dans Firestore).
  void _enrolementConfirme(EnrolementResultat r) {
    if (!mounted) return;
    ref.read(enrolesSessionProvider.notifier).enroler(r.etudiantId);
    ref.invalidate(etudiantsProvider);
    HapticFeedback.heavyImpact();
    showToast(context, 'Enrôlement facial enregistré ✓');
    context.pop();
  }

  void _terminer(Etudiant e) {
    ref.read(enrolesSessionProvider.notifier).enroler(e.id);
    showToast(context, '${e.nomComplet} est enrôlé(e) ✓');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.useMock) {
      return F9CaptureScreen(
        id: widget.etudiantId,
        enrolement: true,
        onEnrolementReussi: _enrolementConfirme,
      );
    }
    final e = MockData.etudiant(widget.etudiantId);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Enrôlement facial · Démo',
              subtitle: e.nomComplet,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: _Stepper(etape: _etape),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.06, 0),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                child: switch (_etape) {
                  0 => _consentementView(e),
                  1 => _captureView(),
                  _ => _verificationView(),
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(child: _action(e)),
    );
  }

  Widget _action(Etudiant e) {
    switch (_etape) {
      case 0:
        return PrimaryButton(
          label: 'Continuer',
          icon: Icons.arrow_forward_rounded,
          onPressed: _consentement ? () => setState(() => _etape = 1) : null,
        );
      case 1:
        return PrimaryButton(
          label: 'Capturer la photo',
          icon: Icons.photo_camera_rounded,
          onPressed: _capturer,
        );
      default:
        return AnimatedBuilder(
          animation: _verif,
          builder: (context, _) {
            final fini = _verif.isCompleted;
            if (_simulerDeuxVisages && _verif.value > 0.4) {
              return PrimaryButton(
                label: 'Reprendre la photo',
                icon: Icons.refresh_rounded,
                color: AppColors.terracotta,
                onPressed: () => setState(() {
                  _etape = 1;
                  _simulerDeuxVisages = false;
                }),
              );
            }
            return PrimaryButton(
              label: fini ? 'Terminer' : 'Vérification…',
              icon: fini ? Icons.check_rounded : null,
              loading: !fini,
              onPressed: () => _terminer(e),
            );
          },
        );
    }
  }

  // ---------------------------------------------------------- Étape 1
  Widget _consentementView(Etudiant e) {
    return ListView(
      key: const ValueKey(0),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Panel(
          child: Row(
            children: [
              InitialsAvatar(
                initiales: e.initiales,
                index: e.avatarIndex,
                size: 54,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.nomComplet, style: AppText.display(20)),
                    const SizedBox(height: 3),
                    Text(
                      '${e.matricule} · ${e.groupe}',
                      style: AppText.mono(12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text('Avant de commencer', style: AppText.display(22)),
        const SizedBox(height: 12),
        for (final item in const [
          (
            Icons.memory_rounded,
            'Une empreinte numérique de 512 valeurs est calculée à partir du visage.',
          ),
          (
            Icons.no_photography_outlined,
            'La photo n\'est pas conservée après le calcul.',
          ),
          (
            Icons.lock_outline_rounded,
            'L\'empreinte est chiffrée et n\'est jamais envoyée au téléphone.',
          ),
          (
            Icons.delete_sweep_outlined,
            'L\'étudiant peut demander la suppression à tout moment (loi 09-08).',
          ),
          (
            Icons.checklist_rounded,
            'L\'appel manuel reste toujours possible sans biométrie.',
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.majorelleSoft,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(item.$1, size: 18, color: AppColors.majorelle),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Text(item.$2, style: AppText.body(14, height: 1.35)),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _consentement = !_consentement);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _consentement ? AppColors.palmSoft : AppColors.paper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _consentement ? AppColors.palm : AppColors.line,
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: _consentement ? AppColors.palm : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _consentement
                          ? AppColors.palm
                          : AppColors.inkMuted,
                      width: 2,
                    ),
                  ),
                  child: _consentement
                      ? const Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: Colors.white,
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'L\'étudiant a lu ces informations et donné son consentement écrit.',
                    style: AppText.body(14, weight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------- Étape 2
  Widget _captureView() {
    return ListView(
      key: const ValueKey(1),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: AspectRatio(
            aspectRatio: 3 / 4,
            child: Stack(
              fit: StackFit.expand,
              children: [
                F9Camera(
                  key: _cameraKey,
                  showButton: false,
                  onPhoto: (_) => _photoCapturee(),
                ),
                IgnorePointer(
                  child: Center(
                    child: FractionallySizedBox(
                      widthFactor: 0.65,
                      heightFactor: 0.72,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(200),
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 16,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.fade(0.55),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        'Placez le visage dans l\'ovale',
                        style: AppText.body(
                          12.5,
                          weight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Tip(icon: Icons.visibility_outlined, text: 'Regard caméra'),
            _Tip(icon: Icons.wb_sunny_outlined, text: 'Bonne lumière'),
            _Tip(
              icon: Icons.sentiment_neutral_rounded,
              text: 'Expression neutre',
            ),
            _Tip(
              icon: Icons.person_outline_rounded,
              text: 'Seul dans le cadre',
            ),
          ],
        ),
        const SizedBox(height: 14),
        Panel(
          padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
          child: Row(
            children: [
              const Icon(
                Icons.science_outlined,
                color: AppColors.inkSoft,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Démo : simuler 2 visages',
                  style: AppText.body(14, weight: FontWeight.w600),
                ),
              ),
              Switch(
                value: _simulerDeuxVisages,
                activeTrackColor: AppColors.saffron,
                onChanged: (v) => setState(() => _simulerDeuxVisages = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------- Étape 3
  Widget _verificationView() {
    return AnimatedBuilder(
      key: const ValueKey(2),
      animation: _verif,
      builder: (context, _) {
        final v = _verif.value;
        final echec = _simulerDeuxVisages && v > 0.4;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  color: echec
                      ? AppColors.terracottaSoft
                      : (_verif.isCompleted
                            ? AppColors.palmSoft
                            : AppColors.majorelleSoft),
                  borderRadius: BorderRadius.circular(36),
                ),
                child: Icon(
                  echec
                      ? Icons.group_rounded
                      : (_verif.isCompleted
                            ? Icons.verified_rounded
                            : Icons.face_retouching_natural_rounded),
                  size: 54,
                  color: echec
                      ? AppColors.terracotta
                      : (_verif.isCompleted
                            ? AppColors.palm
                            : AppColors.majorelle),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              echec
                  ? 'Plusieurs visages détectés'
                  : (_verif.isCompleted
                        ? 'Enrôlement simulé terminé'
                        : 'Vérification de la photo'),
              textAlign: TextAlign.center,
              style: AppText.display(24),
            ),
            const SizedBox(height: 6),
            Text(
              echec
                  ? 'La photo de référence doit contenir exactement un visage. Reprenez la photo.'
                  : 'Mode démo : vérification simulée, sans serveur.',
              textAlign: TextAlign.center,
              style: AppText.body(14, color: AppColors.inkSoft, height: 1.4),
            ),
            const SizedBox(height: 22),
            for (var i = 0; i < _checks.length; i++)
              _CheckLine(
                titre: (echec && i == 1) ? '2 visages détectés' : _checks[i].$1,
                detail: (echec && i == 1)
                    ? 'MTCNN · rejet de la photo'
                    : _checks[i].$2,
                etat: echec
                    ? (i == 0 ? 1 : (i == 1 ? -1 : 0))
                    : (v >= (i + 1) / _checks.length ? 1 : 0),
              ),
          ],
        );
      },
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.etape});

  final int etape;

  @override
  Widget build(BuildContext context) {
    const labels = ['Consentement', 'Photo', 'Vérification'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 5,
                  decoration: BoxDecoration(
                    color: i <= etape ? AppColors.majorelle : AppColors.line,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${i + 1}. ${labels[i]}',
                  style: AppText.body(
                    11.5,
                    weight: FontWeight.w700,
                    color: i <= etape ? AppColors.ink : AppColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          if (i < labels.length - 1) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.majorelle),
          const SizedBox(width: 6),
          Text(text, style: AppText.body(12.5, weight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _CheckLine extends StatelessWidget {
  const _CheckLine({
    required this.titre,
    required this.detail,
    required this.etat,
  });

  final String titre;
  final String detail;

  /// 1 = ok, 0 = en attente, -1 = échec.
  final int etat;

  @override
  Widget build(BuildContext context) {
    final color = etat == 1
        ? AppColors.palm
        : (etat == -1 ? AppColors.terracotta : AppColors.inkMuted);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: etat == 0 ? AppColors.paper : color,
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2),
            ),
            child: etat == 0
                ? null
                : Icon(
                    etat == 1 ? Icons.check_rounded : Icons.close_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titre,
                  style: AppText.body(
                    14.5,
                    weight: FontWeight.w700,
                    color: etat == 0 ? AppColors.inkMuted : AppColors.ink,
                  ),
                ),
                Text(
                  detail,
                  style: AppText.mono(11, color: AppColors.inkMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
