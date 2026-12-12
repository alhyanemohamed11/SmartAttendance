import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';
import '../application/gestion_providers.dart';
import '../application/gestion_validators.dart';
import '../data/gestion_repository.dart';
import 'gestion_widgets.dart';

/// Ajout d'un groupe : `POST /api/groupes`.
class GroupeFormScreen extends ConsumerStatefulWidget {
  const GroupeFormScreen({super.key});

  @override
  ConsumerState<GroupeFormScreen> createState() => _GroupeFormScreenState();
}

class _GroupeFormScreenState extends ConsumerState<GroupeFormScreen> {
  final _code = TextEditingController();
  final _libelle = TextEditingController();
  final _annee = TextEditingController(text: anneeUniversitaireCourante());
  String? _filiereId;
  bool _submitted = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _libelle.dispose();
    _annee.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (validerCode(_code.text) != null ||
        validerObligatoire(_libelle.text) != null ||
        validerAnnee(_annee.text) != null ||
        _filiereId == null) {
      return;
    }

    setState(() => _loading = true);
    try {
      final g = await ref
          .read(gestionRepositoryProvider)
          .creerGroupe(
            GroupeCreate(
              code: _code.text.trim().toUpperCase(),
              libelle: _libelle.text,
              filiereId: _filiereId!,
              anneeUniversitaire: _annee.text,
            ),
          );
      ref.invalidate(groupesProvider);
      if (!mounted) return;
      showToast(context, 'Groupe « ${g.libelle} » ajouté');
      context.pop();
    } on GestionException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Une erreur est survenue. Réessayez.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _maj(String _) {
    if (_submitted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final filieres = ref.watch(filieresProvider);
    return GestionFormScaffold(
      title: 'Nouveau groupe',
      subtitle: 'Classe d\u2019étudiants',
      submitLabel: 'Ajouter le groupe',
      loading: _loading,
      error: _error,
      onSubmit: _enregistrer,
      children: [
        const FormLabel('Filière'),
        AsyncValueView<List<Filiere>>(
          value: filieres,
          onRetry: () => ref.invalidate(filieresProvider),
          builder: (liste) => liste.isEmpty
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const InfoBanner(
                      icon: Icons.warning_amber_rounded,
                      color: AppColors.saffronDark,
                      background: AppColors.saffronSoft,
                      text: 'Aucune filière : créez-en une avant d\u2019ajouter un groupe.',
                    ),
                    const SizedBox(height: 10),
                    SecondaryButton(
                      label: 'Créer une filière',
                      icon: Icons.add_rounded,
                      onPressed: () => context.push('/admin/filieres/nouvelle'),
                    ),
                  ],
                )
              : ChoiceWrap<Filiere>(
                  items: liste,
                  idOf: (f) => f.id,
                  labelOf: (f) => f.libelle,
                  selectedId: _filiereId,
                  onSelected: (f) => setState(() => _filiereId = f.id),
                  errorText: _submitted && _filiereId == null
                      ? 'Choisissez une filière.'
                      : null,
                ),
        ),
        const SizedBox(height: 20),
        AppTextField(
          label: 'Code',
          controller: _code,
          hint: 'SIT2-G1',
          icon: Icons.tag_rounded,
          errorText: _submitted ? validerCode(_code.text) : null,
          onChanged: _maj,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Libellé',
          controller: _libelle,
          hint: 'SIT2 – G1',
          icon: Icons.groups_rounded,
          errorText: _submitted ? validerObligatoire(_libelle.text) : null,
          onChanged: _maj,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Année universitaire',
          controller: _annee,
          hint: '2026/2027',
          icon: Icons.calendar_today_outlined,
          keyboardType: TextInputType.datetime,
          errorText: _submitted ? validerAnnee(_annee.text) : null,
          onChanged: _maj,
        ),
      ],
    );
  }
}
