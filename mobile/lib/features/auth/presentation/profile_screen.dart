import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/zellige.dart';
import '../application/auth_controller.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, this.showBack = false});

  /// Vrai quand l'écran est poussé (admin) plutôt qu'affiché dans un onglet.
  final bool showBack;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _notifications = true;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    if (user == null) return const Scaffold();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, widget.showBack ? 0 : 16, 20, 130),
          children: [
            if (widget.showBack)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: AppTopBar(title: 'Mon profil'),
              )
            else
              const PageTitle(eyebrow: 'Compte', title: 'Mon profil'),
            const SizedBox(height: 22),
            _ProfileHeader(user: user),
            const SizedBox(height: 18),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(
                children: [
                  InfoRow(
                    icon: Icons.badge_outlined,
                    label: 'Rôle',
                    value: user.role.label,
                  ),
                  const Divider(height: 1),
                  InfoRow(
                    icon: user.role == Role.etudiant
                        ? Icons.groups_outlined
                        : Icons.apartment_rounded,
                    label: user.role == Role.etudiant ? 'Groupe' : 'Service',
                    value: user.detail,
                  ),
                  const Divider(height: 1),
                  InfoRow(
                    icon: Icons.alternate_email_rounded,
                    label: 'Email',
                    value: user.email,
                  ),
                ],
              ),
            ),
            const SectionTitle('Préférences'),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _MenuTile(
                    icon: Icons.notifications_active_outlined,
                    label: 'Notifications push',
                    trailing: Switch(
                      value: _notifications,
                      activeTrackColor: AppColors.majorelle,
                      onChanged: (v) => setState(() => _notifications = v),
                    ),
                  ),
                  if (user.role == Role.etudiant) ...[
                    const Divider(height: 1, indent: 60),
                    _MenuTile(
                      icon: Icons.fingerprint_rounded,
                      label: 'Mes données biométriques',
                      onTap: () => _showBiometrie(context),
                    ),
                  ],
                  const Divider(height: 1, indent: 60),
                  _MenuTile(
                    icon: Icons.privacy_tip_outlined,
                    label: 'Confidentialité (loi 09-08)',
                    onTap: () => _showConfidentialite(context),
                  ),
                  const Divider(height: 1, indent: 60),
                  _MenuTile(
                    icon: Icons.auto_awesome_outlined,
                    label: 'À propos de SmartAttendance',
                    onTap: () => _showAbout(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Panel(
              padding: EdgeInsets.zero,
              onTap: () => ref.read(authControllerProvider).logout(),
              child: const _MenuTile(
                icon: Icons.logout_rounded,
                label: 'Se déconnecter',
                color: AppColors.terracotta,
                showChevron: false,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showBiometrie(BuildContext context) {
    showAppSheet<void>(
      context,
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Données biométriques', style: AppText.display(24)),
          const SizedBox(height: 14),
          const InfoRow(
            icon: Icons.face_rounded,
            label: 'Empreinte faciale',
            value: 'Active',
          ),
          const InfoRow(
            icon: Icons.event_available_rounded,
            label: 'Consentement',
            value: '12 oct. 2026',
          ),
          const InfoRow(
            icon: Icons.lock_outline_rounded,
            label: 'Stockage',
            value: 'Chiffré (512 valeurs)',
          ),
          const SizedBox(height: 10),
          const InfoBanner(
            text: 'Aucune photo n\'est conservée : seule une représentation numérique chiffrée de votre visage est stockée. Vous pouvez demander sa suppression à tout moment ; l\'appel manuel reste toujours possible.',
            icon: Icons.verified_user_outlined,
          ),
          const SizedBox(height: 18),
          SecondaryButton(
            label: 'Demander la suppression',
            icon: Icons.delete_outline_rounded,
            color: AppColors.terracotta,
            onPressed: () {
              Navigator.of(ctx).pop();
              showToast(
                context,
                'Demande de suppression envoyée à l\'administration.',
              );
            },
          ),
        ],
      ),
    );
  }

  void _showConfidentialite(BuildContext context) {
    showAppSheet<void>(
      context,
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Vos données, vos droits', style: AppText.display(24)),
          const SizedBox(height: 14),
          for (final item in const [
            (
              'Photos de classe supprimées après analyse',
              Icons.auto_delete_outlined,
            ),
            ('Empreintes chiffrées au repos, clé hors base', Icons.key_rounded),
            (
              'L\'IA propose, le professeur valide toujours',
              Icons.how_to_reg_outlined,
            ),
            ('Conformité loi 09-08 / déclaration CNDP', Icons.gavel_rounded),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.majorelleSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(item.$2, color: AppColors.majorelle, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.$1,
                      style: AppText.body(14, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _showAbout(BuildContext context) {
    showAppSheet<void>(
      context,
      (ctx) => Column(
        children: [
          const LogoMark(size: 72),
          const SizedBox(height: 14),
          Text('SmartAttendance', style: AppText.display(26)),
          const SizedBox(height: 4),
          Text('Version 1.0 · maquettes (semaine 1)', style: AppText.mono(12)),
          const SizedBox(height: 18),
          Text(
            'Gestion des présences par appel manuel, reconnaissance faciale et vérification vocale.',
            textAlign: TextAlign.center,
            style: AppText.body(14, color: AppColors.inkSoft, height: 1.45),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.sand,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                Text('CONÇU PAR', style: AppText.eyebrow()),
                const SizedBox(height: 8),
                Text(
                  'Rajae · Mohamed · Bilal · Marwa',
                  style: AppText.display(17),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'SIT2 · FST Marrakech · Université Cadi Ayyad',
                  style: AppText.body(12.5, color: AppColors.inkSoft),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return HeroCard(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: AppColors.saffron, width: 2),
            ),
            child: InitialsAvatar(
              initiales: user.initiales,
              index: user.avatarIndex,
              size: 72,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.nomComplet,
                  style: AppText.display(22, color: Colors.white),
                  maxLines: 2,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.saffron,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    user.role.label,
                    style: AppText.body(
                      12,
                      weight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.label,
    this.onTap,
    this.trailing,
    this.color = AppColors.ink,
    this.showChevron = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color color;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color == AppColors.ink
                    ? AppColors.sand
                    : AppColors.terracottaSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: AppText.body(15, weight: FontWeight.w600, color: color),
              ),
            ),
            if (trailing != null)
              trailing!
            else if (showChevron)
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.inkMuted,
              ),
          ],
        ),
      ),
    );
  }
}
