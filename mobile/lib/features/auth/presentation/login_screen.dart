import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/mock_data.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/zellige.dart';
import '../application/auth_controller.dart';
import '../data/auth_repository.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  Role _role = Role.professeur;
  late final TextEditingController _email =
      TextEditingController(text: MockData.emailDemo(Role.professeur));
  final TextEditingController _password = TextEditingController(text: 'demo2026');
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _selectRole(Role r) {
    HapticFeedback.selectionClick();
    setState(() {
      _role = r;
      _email.text = MockData.emailDemo(r);
      _error = null;
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider).login(
            email: _email.text.trim(),
            password: _password.text,
            role: _role,
          );
      // La redirection vers l'espace du rôle est faite par go_router.
    } on AuthException catch (e) {
      HapticFeedback.heavyImpact();
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ---------- En-tête Majorelle
            ClipRRect(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [AppColors.majorelle, AppColors.majorelleDeep],
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: ZelligePainter(color: Colors.white.fade(0.08), cell: 52),
                    ),
                  ),
                  Positioned(
                    right: -60,
                    bottom: -70,
                    child: Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.saffron.fade(0.18),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(24, top + 28, 24, 34),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const LogoMark(size: 44),
                            const SizedBox(width: 12),
                            Text('SmartAttendance', style: AppText.body(16, weight: FontWeight.w800, color: Colors.white)),
                          ],
                        ),
                        const SizedBox(height: 44),
                        Text('Bon retour.', style: AppText.display(42, color: Colors.white)),
                        const SizedBox(height: 10),
                        Text(
                          'Connectez-vous pour gérer vos présences.',
                          style: AppText.body(15, color: Colors.white.fade(0.78)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ---------- Formulaire
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('ESPACE', style: AppText.eyebrow()),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final r in Role.values) ...[
                        if (r != Role.values.first) const SizedBox(width: 8),
                        Expanded(
                          child: _RoleTile(
                            role: r,
                            selected: _role == r,
                            onTap: () => _selectRole(r),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 22),
                  AppTextField(
                    label: 'Email universitaire',
                    controller: _email,
                    icon: Icons.alternate_email_rounded,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    label: 'Mot de passe',
                    controller: _password,
                    icon: Icons.lock_outline_rounded,
                    obscure: _obscure,
                    errorText: _error,
                    suffix: IconButton(
                      icon: Icon(
                        _obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                        color: AppColors.inkMuted,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => showToast(
                        context,
                        'Un lien de réinitialisation sera envoyé (semaine 2).',
                        icon: Icons.mail_outline_rounded,
                      ),
                      child: const Text('Mot de passe oublié ?'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  PrimaryButton(
                    label: 'Se connecter',
                    icon: Icons.arrow_forward_rounded,
                    loading: _loading,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.shield_outlined, size: 16, color: AppColors.inkMuted),
                      const SizedBox(width: 6),
                      Text('Connexion chiffrée · session JWT', style: AppText.mono(11, color: AppColors.inkMuted)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({required this.role, required this.selected, required this.onTap});

  final Role role;
  final bool selected;
  final VoidCallback onTap;

  IconData get _icon => switch (role) {
        Role.admin => Icons.admin_panel_settings_rounded,
        Role.professeur => Icons.co_present_rounded,
        Role.etudiant => Icons.school_rounded,
      };

  String get _label => switch (role) {
        Role.admin => 'Admin',
        Role.professeur => 'Professeur',
        Role.etudiant => 'Étudiant',
      };

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? AppColors.ink : AppColors.paper,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? AppColors.ink : AppColors.line),
        ),
        child: Column(
          children: [
            Icon(_icon, color: selected ? AppColors.saffron : AppColors.inkSoft),
            const SizedBox(height: 6),
            Text(
              _label,
              style: AppText.body(12.5, weight: FontWeight.w700, color: selected ? AppColors.paper : AppColors.ink),
            ),
          ],
        ),
      ),
    );
  }
}
