import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/mock/mock_data.dart';
import '../../../core/models/models.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/zellige.dart';
import '../application/auth_controller.dart';
import '../data/auth_exception.dart';
import 'mot_de_passe_oublie_sheet.dart';
import 'server_config_screen.dart'; // NOUVEAU

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  static final RegExp _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// Sélecteur de rôle : uniquement en mode fictif (démo). En mode réel,
  /// le rôle vient du profil renvoyé par FastAPI.
  Role _role = Role.professeur;
  late final TextEditingController _email = TextEditingController(
    text: AppConfig.useMock ? MockData.emailDemo(Role.professeur) : '',
  );
  late final TextEditingController _password = TextEditingController(
    text: AppConfig.useMock ? 'demo2026' : '',
  );
  bool _obscure = true;
  bool _loading = false;
  String? _emailError;
  String? _passwordError;

  /// Erreur de connexion (Firebase ou API).
  String? _error;

  /// Information venant de la session précédente (« session expirée »…).
  String? _notice;

  @override
  void initState() {
    super.initState();
    _notice = ref.read(authControllerProvider).takeSessionMessage();
    if (!AppConfig.useMock) _prefillLastEmail();
  }

  Future<void> _prefillLastEmail() async {
    final last = await ref.read(secureStoreProvider).readLastEmail();
    if (!mounted || last == null || _email.text.isNotEmpty) return;
    _email.text = last;
  }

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
      _emailError = null;
      _passwordError = null;
    });
  }

  Future<void> _submit() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();

    final email = _email.text.trim();
    final password = _password.text;
    final emailError = email.isEmpty
        ? 'L\u2019email est requis.'
        : (_emailRe.hasMatch(email) ? null : 'Adresse email invalide.');
    final passwordError = password.isEmpty
        ? 'Le mot de passe est requis.'
        : null;

    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
      _error = null;
      _notice = null;
    });
    if (emailError != null || passwordError != null) {
      HapticFeedback.heavyImpact();
      return;
    }

    setState(() => _loading = true);
    try {
      await ref
          .read(authControllerProvider)
          .login(
            email: email,
            password: password,
            role: AppConfig.useMock ? _role : null,
          );
      // La redirection vers l'espace du rôle est faite par go_router.
    } on AuthException catch (e) {
      HapticFeedback.heavyImpact();
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      HapticFeedback.heavyImpact();
      if (mounted)
        setState(() => _error = 'Une erreur est survenue. Réessayez.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // NOUVEAU : ouvrir les paramètres du serveur.
  Future<void> _openServerConfig() async {
    if (_loading) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (context) => const ServerConfigScreen(),
      ),
    );
    if (!mounted || changed != true) return;
    setState(() {
      _error = null;
      _notice = 'Configuration du serveur enregistrée.';
      _passwordError = null;
      if (!AppConfig.useMock) _password.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final banner = _error ?? _notice;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---------- En-tête Majorelle
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(36),
                ),
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.majorelle,
                              AppColors.majorelleDeep,
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: CustomPaint(
                        painter: ZelligePainter(
                          color: Colors.white.fade(0.08),
                          cell: 52,
                        ),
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
                              Expanded(
                                child: Text(
                                  'SmartAttendance',
                                  style: AppText.body(
                                    16,
                                    weight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              // NOUVEAU
                              IconButton(
                                onPressed: _loading ? null : _openServerConfig,
                                icon: const Icon(Icons.settings_outlined,
                                    color: Colors.white),
                                tooltip: 'Configuration du serveur',
                              ),
                            ],
                          ),
                          const SizedBox(height: 44),
                          Text(
                            'Bon retour.',
                            style: AppText.display(42, color: Colors.white),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Connectez-vous pour gérer vos présences.',
                            style: AppText.body(
                              15,
                              color: Colors.white.fade(0.78),
                            ),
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
                    if (AppConfig.useMock) ...[
                      Text('ESPACE (DÉMO)', style: AppText.eyebrow()),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          for (final r in Role.values) ...[
                            if (r != Role.values.first)
                              const SizedBox(width: 8),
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
                    ],
                    if (banner != null) ...[
                      _MessageBanner(text: banner, isError: _error != null),
                      const SizedBox(height: 16),
                    ],
                    AppTextField(
                      label: 'Email universitaire',
                      controller: _email,
                      icon: Icons.alternate_email_rounded,
                      keyboardType: TextInputType.emailAddress,
                      errorText: _emailError,
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Mot de passe',
                      controller: _password,
                      icon: Icons.lock_outline_rounded,
                      obscure: _obscure,
                      errorText: _passwordError,
                      suffix: IconButton(
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_rounded
                              : Icons.visibility_off_rounded,
                          color: AppColors.inkMuted,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _loading
                            ? null
                            : () => ouvrirMotDePasseOublie(
                                context,
                                _email.text,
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
                    // NOUVEAU : accès et adresse actuelle du serveur.
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: _loading ? null : _openServerConfig,
                      icon: const Icon(Icons.dns_outlined),
                      label: const Text('Configurer le serveur'),
                    ),
                    Text(
                      AppConfig.apiBaseUrl,
                      textAlign: TextAlign.center,
                      style: AppText.mono(11, color: AppColors.inkMuted),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.shield_outlined,
                          size: 16,
                          color: AppColors.inkMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          AppConfig.useMock
                              ? 'Mode démonstration · données fictives'
                              : 'Firebase Authentication',
                          style: AppText.mono(11, color: AppColors.inkMuted),
                        ),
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

/// Message d'erreur de connexion ou information de session.
class _MessageBanner extends StatelessWidget {
  const _MessageBanner({required this.text, required this.isError});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.terracotta : AppColors.majorelle;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isError ? AppColors.terracottaSoft : AppColors.majorelleSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AppText.body(13.5, weight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({
    required this.role,
    required this.selected,
    required this.onTap,
  });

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
            Icon(
              _icon,
              color: selected ? AppColors.saffron : AppColors.inkSoft,
            ),
            const SizedBox(height: 6),
            Text(
              _label,
              style: AppText.body(
                12.5,
                weight: FontWeight.w700,
                color: selected ? AppColors.paper : AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
