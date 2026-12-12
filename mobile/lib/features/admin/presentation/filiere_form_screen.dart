import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/requests.dart';
import '../../../core/widgets/common.dart';
import '../application/gestion_providers.dart';
import '../application/gestion_validators.dart';
import '../data/gestion_repository.dart';
import 'gestion_widgets.dart';

/// Ajout d'une filière : `POST /api/filieres`.
class FiliereFormScreen extends ConsumerStatefulWidget {
  const FiliereFormScreen({super.key});

  @override
  ConsumerState<FiliereFormScreen> createState() => _FiliereFormScreenState();
}

class _FiliereFormScreenState extends ConsumerState<FiliereFormScreen> {
  final _code = TextEditingController();
  final _libelle = TextEditingController();
  bool _submitted = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _libelle.dispose();
    super.dispose();
  }

  void _maj(String _) {
    if (_submitted) setState(() {});
  }

  String? _errCode() => _submitted ? validerCode(_code.text) : null;
  String? _errLibelle() =>
      _submitted ? validerObligatoire(_libelle.text) : null;

  Future<void> _enregistrer() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (validerCode(_code.text) != null ||
        validerObligatoire(_libelle.text) != null)
      return;

    setState(() => _loading = true);
    try {
      final f = await ref
          .read(gestionRepositoryProvider)
          .creerFiliere(
            FiliereCreate(
              code: _code.text.trim().toUpperCase(),
              libelle: _libelle.text,
            ),
          );
      ref.invalidate(filieresProvider);
      if (!mounted) return;
      showToast(context, 'Filière « ${f.libelle} » ajoutée');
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
    return GestionFormScaffold(
      title: 'Nouvelle filière',
      subtitle: 'Référentiel pédagogique',
      submitLabel: 'Ajouter la filière',
      loading: _loading,
      error: _error,
      onSubmit: _enregistrer,
      children: [
        const SizedBox(height: 10),
        AppTextField(
          label: 'Code',
          controller: _code,
          hint: 'SIT',
          icon: Icons.tag_rounded,
          errorText: _errCode(),
          onChanged: _maj,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Libellé',
          controller: _libelle,
          hint: 'Sécurité IT',
          icon: Icons.account_tree_outlined,
          errorText: _errLibelle(),
          onChanged: _maj,
        ),
        const SizedBox(height: 14),
        const InfoBanner(
          text: 'Le code ne pourra plus être modifié après la création.',
        ),
      ],
    );
  }
}
