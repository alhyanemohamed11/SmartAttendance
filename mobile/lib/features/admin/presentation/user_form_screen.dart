import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../application/admin_providers.dart';
import '../application/gestion_providers.dart';
import '../application/gestion_validators.dart';
import '../data/gestion_repository.dart';
import 'gestion_widgets.dart';

/// Création d'un compte : `POST /api/utilisateurs`.
///
/// Étudiant : matricule + groupe. Professeur / administrateur : département.
class UserFormScreen extends ConsumerStatefulWidget {
  const UserFormScreen({super.key});

  @override
  ConsumerState<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends ConsumerState<UserFormScreen> {
  final _prenom = TextEditingController();
  final _nom = TextEditingController();
  final _email = TextEditingController();
  final _matricule = TextEditingController();
  final _motDePasse = TextEditingController();
  Role _role = Role.etudiant;
  String? _groupeId;
  String? _departement;
  bool _actif = true;
  bool _submitted = false;
  bool _loading = false;
  String? _error;

  static const _departements = [
    'Département Informatique',
    'Département Réseaux',
    'Département Droit & Gestion',
  ];

  @override
  void dispose() {
    _prenom.dispose();
    _nom.dispose();
    _email.dispose();
    _matricule.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  void _maj(String _) {
    if (_submitted) setState(() {});
  }

  bool get _etudiant => _role == Role.etudiant;

  Future<void> _enregistrer() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitted = true;
      _error = null;
    });
    final invalide =
        validerObligatoire(_prenom.text) != null ||
        validerObligatoire(_nom.text) != null ||
        validerEmail(_email.text) != null ||
        validerMotDePasseInitial(_motDePasse.text) != null ||
        (_etudiant
            ? (validerMatricule(_matricule.text) != null || _groupeId == null)
            : _departement == null);
    if (invalide) return;

    setState(() => _loading = true);
    try {
      final resultat = await ref
          .read(gestionRepositoryProvider)
          .creerUtilisateur(
            UtilisateurCreate(
              email: _email.text,
              prenom: _prenom.text,
              nom: _nom.text,
              role: _role,
              motDePasseInitial: _motDePasse.text.isEmpty
                  ? null
                  : _motDePasse.text,
              departement: _etudiant ? null : _departement,
              matricule: _etudiant
                  ? _matricule.text.trim().toUpperCase()
                  : null,
              groupeId: _etudiant ? _groupeId : null,
              actif: _actif,
            ),
          );
      // La liste des comptes reste alimentée par AdminRepository (F8).
      ref.invalidate(comptesProvider);
      ref.invalidate(etudiantsProvider);
      ref.invalidate(dashboardProvider);
      if (!mounted) return;
      showToast(context, 'Compte créé pour ${resultat.utilisateur.nomComplet}');
      final temporaire = resultat.motDePasseTemporaire;
      if (temporaire != null) await _afficherMotDePasse(temporaire);
      if (mounted) context.pop();
    } on GestionException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Une erreur est survenue. Réessayez.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _afficherMotDePasse(String motDePasse) {
    return showAppSheet<void>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Mot de passe temporaire', style: AppText.display(22)),
          const SizedBox(height: 8),
          Text(
            'Transmettez-le à l\u2019utilisateur. Il n\u2019est affiché qu\u2019une seule fois et n\u2019est pas conservé.',
            style: AppText.body(14, color: AppColors.inkSoft, height: 1.4),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.sand,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.line),
            ),
            child: SelectableText(
              motDePasse,
              textAlign: TextAlign.center,
              style: AppText.mono(
                18,
                color: AppColors.ink,
                weight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 16),
          SecondaryButton(
            label: 'Copier',
            icon: Icons.copy_rounded,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: motDePasse));
              showToast(ctx, 'Mot de passe copié');
            },
          ),
          const SizedBox(height: 10),
          PrimaryButton(
            label: 'Terminé',
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groupes = ref.watch(groupesProvider);

    return GestionFormScaffold(
      title: 'Nouveau compte',
      subtitle: 'Création du compte et du profil',
      submitLabel: 'Créer le compte',
      loading: _loading,
      error: _error,
      onSubmit: _enregistrer,
      children: [
        const SizedBox(height: 10),
        Text('RÔLE', style: AppText.eyebrow()),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            for (final r in Role.values)
              FilterPill(
                label: r.label,
                selected: _role == r,
                onTap: () => setState(() => _role = r),
              ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: 'Prénom',
                controller: _prenom,
                errorText: _submitted ? validerObligatoire(_prenom.text) : null,
                onChanged: _maj,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppTextField(
                label: 'Nom',
                controller: _nom,
                errorText: _submitted ? validerObligatoire(_nom.text) : null,
                onChanged: _maj,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Email universitaire',
          controller: _email,
          hint: 'prenom.nom@fstg.ac.ma',
          icon: Icons.alternate_email_rounded,
          keyboardType: TextInputType.emailAddress,
          errorText: _submitted ? validerEmail(_email.text) : null,
          onChanged: _maj,
        ),
        if (_etudiant) ...[
          const SizedBox(height: 16),
          AppTextField(
            label: 'Matricule',
            controller: _matricule,
            hint: 'SIT24-001',
            icon: Icons.badge_outlined,
            errorText: _submitted ? validerMatricule(_matricule.text) : null,
            onChanged: _maj,
          ),
          const FormLabel('Groupe'),
          AsyncValueView<List<Groupe>>(
            value: groupes,
            onRetry: () => ref.invalidate(groupesProvider),
            builder: (liste) => liste.isEmpty
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const InfoBanner(
                        icon: Icons.warning_amber_rounded,
                        color: AppColors.saffronDark,
                        background: AppColors.saffronSoft,
                        text: 'Aucun groupe : créez-en un avant d\u2019ajouter un étudiant.',
                      ),
                      const SizedBox(height: 10),
                      SecondaryButton(
                        label: 'Créer un groupe',
                        icon: Icons.add_rounded,
                        onPressed: () => context.push('/admin/groupes/nouveau'),
                      ),
                    ],
                  )
                : ChoiceWrap<Groupe>(
                    items: liste,
                    idOf: (g) => g.id,
                    labelOf: (g) => g.libelle,
                    selectedId: _groupeId,
                    onSelected: (g) => setState(() => _groupeId = g.id),
                    errorText: _submitted && _groupeId == null
                        ? 'Choisissez un groupe.'
                        : null,
                  ),
          ),
        ] else ...[
          const FormLabel('Service'),
          ChoiceWrap<String>(
            items: _departements,
            idOf: (d) => d,
            labelOf: (d) => d,
            selectedId: _departement,
            onSelected: (d) => setState(() => _departement = d),
            errorText: _submitted && _departement == null
                ? 'Choisissez un service.'
                : null,
          ),
        ],
        const SizedBox(height: 20),
        AppTextField(
          label: 'Mot de passe initial (facultatif)',
          controller: _motDePasse,
          hint: '8 caractères minimum, sinon généré',
          icon: Icons.lock_outline_rounded,
          obscure: true,
          errorText: _submitted
              ? validerMotDePasseInitial(_motDePasse.text)
              : null,
          onChanged: _maj,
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
                    Text(
                      'Compte actif',
                      style: AppText.body(15, weight: FontWeight.w700),
                    ),
                    Text(
                      'Peut se connecter immédiatement',
                      style: AppText.body(12.5, color: AppColors.inkSoft),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _actif,
                activeTrackColor: AppColors.majorelle,
                onChanged: (v) => setState(() => _actif = v),
              ),
            ],
          ),
        ),
        if (_etudiant) ...[
          const SizedBox(height: 14),
          const InfoBanner(
            icon: Icons.face_retouching_natural_rounded,
            text: 'L\'enrôlement facial se fait ensuite, après recueil du consentement de l\'étudiant.',
          ),
        ],
      ],
    );
  }
}
