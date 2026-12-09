import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/mock/mock_data.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../application/admin_providers.dart';

class UserFormScreen extends ConsumerStatefulWidget {
  const UserFormScreen({super.key});

  @override
  ConsumerState<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends ConsumerState<UserFormScreen> {
  final _prenom = TextEditingController();
  final _nom = TextEditingController();
  final _email = TextEditingController();
  Role _role = Role.etudiant;
  String _groupe = MockData.g1;
  bool _actif = true;
  bool _submitted = false;

  static const _groupes = [MockData.g1, MockData.g2, 'IRISI2', 'GI1 – G1'];
  static const _departements = ['Département Informatique', 'Département Réseaux', 'Département Droit & Gestion'];

  @override
  void dispose() {
    _prenom.dispose();
    _nom.dispose();
    _email.dispose();
    super.dispose();
  }

  String? _err(TextEditingController c, {bool email = false}) {
    if (!_submitted) return null;
    if (c.text.trim().isEmpty) return 'Champ obligatoire';
    if (email && !c.text.contains('@')) return 'Email invalide';
    return null;
  }

  void _enregistrer() {
    setState(() => _submitted = true);
    if (_err(_prenom) != null || _err(_nom) != null || _err(_email, email: true) != null) return;
    final users = ref.read(utilisateursProvider);
    final user = AppUser(
      id: 'n${users.length + 1}',
      prenom: _prenom.text.trim(),
      nom: _nom.text.trim(),
      email: _email.text.trim(),
      role: _role,
      detail: _groupe,
      actif: _actif,
      avatarIndex: users.length % 8,
    );
    ref.read(utilisateursProvider.notifier).ajouter(user);
    showToast(context, 'Compte créé pour ${user.nomComplet}');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final options = _role == Role.etudiant ? _groupes : _departements;
    if (!options.contains(_groupe)) _groupe = options.first;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppTopBar(title: 'Nouveau compte', subtitle: 'Identifiants envoyés par email'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                children: [
                  Text('RÔLE', style: AppText.eyebrow()),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final r in Role.values)
                        FilterPill(label: r.label, selected: _role == r, onTap: () => setState(() => _role = r)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(child: AppTextField(label: 'Prénom', controller: _prenom, errorText: _err(_prenom))),
                      const SizedBox(width: 12),
                      Expanded(child: AppTextField(label: 'Nom', controller: _nom, errorText: _err(_nom))),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    label: 'Email universitaire',
                    controller: _email,
                    hint: 'prenom.nom@fstg.ac.ma',
                    icon: Icons.alternate_email_rounded,
                    keyboardType: TextInputType.emailAddress,
                    errorText: _err(_email, email: true),
                  ),
                  const SizedBox(height: 20),
                  Text(_role == Role.etudiant ? 'GROUPE' : 'SERVICE', style: AppText.eyebrow()),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final g in options)
                        FilterPill(label: g, selected: _groupe == g, onTap: () => setState(() => _groupe = g)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Panel(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Compte actif', style: AppText.body(15, weight: FontWeight.w700)),
                              Text('Peut se connecter immédiatement', style: AppText.body(12.5, color: AppColors.inkSoft)),
                            ],
                          ),
                        ),
                        Switch(value: _actif, activeTrackColor: AppColors.majorelle, onChanged: (v) => setState(() => _actif = v)),
                      ],
                    ),
                  ),
                  if (_role == Role.etudiant) ...[
                    const SizedBox(height: 14),
                    const InfoBanner(
                      icon: Icons.face_retouching_natural_rounded,
                      text: 'L\'enrôlement facial se fait ensuite, après recueil du consentement de l\'étudiant.',
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        child: PrimaryButton(label: 'Créer le compte', icon: Icons.check_rounded, onPressed: _enregistrer),
      ),
    );
  }
}
