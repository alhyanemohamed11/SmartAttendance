import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import '../../../core/widgets/common.dart';
import '../application/gestion_providers.dart';
import '../data/gestion_repository.dart';
import 'gestion_widgets.dart';

/// Ajout d'une affectation professeur / module / groupe :
/// `POST /api/affectations`.
class AffectationFormScreen extends ConsumerStatefulWidget {
  const AffectationFormScreen({super.key});

  @override
  ConsumerState<AffectationFormScreen> createState() =>
      _AffectationFormScreenState();
}

class _AffectationFormScreenState extends ConsumerState<AffectationFormScreen> {
  String? _profId;
  String? _moduleId;
  String? _groupeId;
  bool _submitted = false;
  bool _loading = false;
  String? _error;

  Future<void> _enregistrer() async {
    if (_loading) return;
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (_profId == null || _moduleId == null || _groupeId == null) return;

    setState(() => _loading = true);
    try {
      await ref
          .read(gestionRepositoryProvider)
          .creerAffectation(
            AffectationCreate(
              professeurId: _profId!,
              moduleId: _moduleId!,
              groupeId: _groupeId!,
            ),
          );
      ref.invalidate(affectationsProvider);
      if (!mounted) return;
      showToast(context, 'Affectation ajoutée');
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

  @override
  Widget build(BuildContext context) {
    final profs = ref.watch(professeursProvider);
    final modules = ref.watch(modulesProvider);
    final groupes = ref.watch(groupesProvider);

    return GestionFormScaffold(
      title: 'Nouvelle affectation',
      subtitle: 'Professeur · module · groupe',
      submitLabel: 'Affecter',
      loading: _loading,
      error: _error,
      onSubmit: _enregistrer,
      children: [
        const FormLabel('Professeur'),
        AsyncValueView<List<AppUser>>(
          value: profs,
          onRetry: () => ref.invalidate(professeursProvider),
          builder: (liste) => ChoiceWrap<AppUser>(
            items: liste,
            idOf: (p) => p.id,
            labelOf: (p) => p.nomComplet,
            selectedId: _profId,
            emptyText: 'Aucun professeur actif : créez un compte professeur.',
            onSelected: (p) => setState(() => _profId = p.id),
            errorText: _submitted && _profId == null
                ? 'Choisissez un professeur.'
                : null,
          ),
        ),
        const FormLabel('Module'),
        AsyncValueView<List<ModuleInfo>>(
          value: modules,
          onRetry: () => ref.invalidate(modulesProvider),
          builder: (liste) => ChoiceWrap<ModuleInfo>(
            items: liste,
            idOf: (m) => m.id,
            labelOf: (m) => m.libelle,
            selectedId: _moduleId,
            emptyText: 'Aucun module : créez-en un d\u2019abord.',
            onSelected: (m) => setState(() => _moduleId = m.id),
            errorText: _submitted && _moduleId == null
                ? 'Choisissez un module.'
                : null,
          ),
        ),
        const FormLabel('Groupe'),
        AsyncValueView<List<Groupe>>(
          value: groupes,
          onRetry: () => ref.invalidate(groupesProvider),
          builder: (liste) => ChoiceWrap<Groupe>(
            items: liste,
            idOf: (g) => g.id,
            labelOf: (g) => g.libelle,
            selectedId: _groupeId,
            emptyText: 'Aucun groupe : créez-en un d\u2019abord.',
            onSelected: (g) => setState(() => _groupeId = g.id),
            errorText: _submitted && _groupeId == null
                ? 'Choisissez un groupe.'
                : null,
          ),
        ),
        const SizedBox(height: 18),
        const InfoBanner(
          text: 'Une séance ne peut être planifiée que pour une combinaison professeur, module et groupe déjà affectée.',
        ),
      ],
    );
  }
}
