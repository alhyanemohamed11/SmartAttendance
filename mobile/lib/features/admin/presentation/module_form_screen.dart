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

/// Ajout d'un module : `POST /api/modules`.
class ModuleFormScreen extends ConsumerStatefulWidget {
  const ModuleFormScreen({super.key});

  @override
  ConsumerState<ModuleFormScreen> createState() => _ModuleFormScreenState();
}

class _ModuleFormScreenState extends ConsumerState<ModuleFormScreen> {
  final _code = TextEditingController();
  final _libelle = TextEditingController();
  final _heures = TextEditingController();
  String? _filiereId;
  bool _submitted = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _libelle.dispose();
    _heures.dispose();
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
        validerHeures(_heures.text) != null ||
        _filiereId == null) {
      return;
    }

    setState(() => _loading = true);
    try {
      final m = await ref
          .read(gestionRepositoryProvider)
          .creerModule(
            ModuleCreate(
              code: _code.text.trim().toUpperCase(),
              libelle: _libelle.text,
              filiereId: _filiereId!,
              heures: int.parse(_heures.text.trim()),
            ),
          );
      ref.invalidate(modulesProvider);
      if (!mounted) return;
      showToast(context, 'Module « ${m.libelle} » ajouté');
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
      title: 'Nouveau module',
      subtitle: 'Matière enseignée',
      submitLabel: 'Ajouter le module',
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
                      text: 'Aucune filière : créez-en une avant d\u2019ajouter un module.',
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
          hint: 'SIT201',
          icon: Icons.tag_rounded,
          errorText: _submitted ? validerCode(_code.text) : null,
          onChanged: _maj,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Libellé',
          controller: _libelle,
          hint: 'Cryptographie',
          icon: Icons.menu_book_outlined,
          errorText: _submitted ? validerObligatoire(_libelle.text) : null,
          onChanged: _maj,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Volume horaire (heures)',
          controller: _heures,
          hint: '42',
          icon: Icons.schedule_rounded,
          keyboardType: TextInputType.number,
          errorText: _submitted ? validerHeures(_heures.text) : null,
          onChanged: _maj,
        ),
      ],
    );
  }
}
