import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../application/auth_controller.dart';
import '../data/auth_exception.dart';

/// Ouvre la feuille « Mot de passe oublié », pré-remplie avec [email].
Future<void> ouvrirMotDePasseOublie(BuildContext context, String email) {
  return showAppSheet<void>(
    context,
    (ctx) => MotDePasseOublieSheet(emailInitial: email),
  );
}

/// Demande d'un lien de réinitialisation (Firebase Authentication).
///
/// Le message de confirmation est le même que l'adresse ait un compte ou
/// non : l'écran ne révèle jamais quels emails sont inscrits.
class MotDePasseOublieSheet extends ConsumerStatefulWidget {
  const MotDePasseOublieSheet({super.key, this.emailInitial = ''});

  final String emailInitial;

  @override
  ConsumerState<MotDePasseOublieSheet> createState() =>
      _MotDePasseOublieSheetState();
}

class _MotDePasseOublieSheetState extends ConsumerState<MotDePasseOublieSheet> {
  static final RegExp _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  late final TextEditingController _email = TextEditingController(
    text: widget.emailInitial.trim(),
  );
  bool _envoi = false;
  bool _envoye = false;
  String? _erreurEmail;
  String? _erreur;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    if (_envoi) return;
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final erreurEmail = email.isEmpty
        ? 'L\u2019email est requis.'
        : (_emailRe.hasMatch(email) ? null : 'Adresse email invalide.');
    setState(() {
      _erreurEmail = erreurEmail;
      _erreur = null;
    });
    if (erreurEmail != null) {
      HapticFeedback.heavyImpact();
      return;
    }

    setState(() => _envoi = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .demanderReinitialisationMotDePasse(email);
      if (mounted) setState(() => _envoye = true);
    } on AuthException catch (e) {
      HapticFeedback.heavyImpact();
      if (mounted) setState(() => _erreur = e.message);
    } catch (_) {
      HapticFeedback.heavyImpact();
      if (mounted) {
        setState(() => _erreur = 'Envoi impossible pour le moment. Réessayez.');
      }
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_envoye) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Vérifiez votre boîte mail', style: AppText.display(24)),
          const SizedBox(height: 10),
          Text(
            'Si un compte existe pour ${_email.text.trim()}, un email '
            'contenant un lien de réinitialisation vient d\u2019être envoyé. '
            'Ouvrez-le pour choisir un nouveau mot de passe, puis '
            'reconnectez-vous.\n\nPensez à regarder dans les Spams. '
            'Le lien expire au bout d\u2019une heure.',
            style: AppText.body(14, color: AppColors.inkSoft, height: 1.45),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'Retour à la connexion',
            icon: Icons.check_rounded,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Mot de passe oublié', style: AppText.display(24)),
        const SizedBox(height: 8),
        Text(
          'Saisissez l\u2019email de votre compte : nous vous enverrons un '
          'lien pour choisir un nouveau mot de passe.',
          style: AppText.body(14, color: AppColors.inkSoft, height: 1.45),
        ),
        const SizedBox(height: 18),
        AppTextField(
          label: 'Email du compte',
          controller: _email,
          icon: Icons.alternate_email_rounded,
          keyboardType: TextInputType.emailAddress,
          errorText: _erreurEmail,
        ),
        if (_erreur != null) ...[
          const SizedBox(height: 12),
          Text(
            _erreur!,
            style: AppText.body(13, color: AppColors.terracotta),
          ),
        ],
        const SizedBox(height: 18),
        PrimaryButton(
          label: 'Envoyer le lien',
          icon: Icons.mail_outline_rounded,
          loading: _envoi,
          onPressed: _envoi ? null : _envoyer,
        ),
        const SizedBox(height: 8),
        SecondaryButton(
          label: 'Annuler',
          onPressed: _envoi ? null : () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
