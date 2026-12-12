import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/common.dart';
import '../data/gestion_repository.dart';

/// Petit titre de section d'un formulaire.
class FormLabel extends StatelessWidget {
  const FormLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(text.toUpperCase(), style: AppText.eyebrow()),
  );
}

/// Choix unique parmi une liste, sous forme de pastilles.
/// La sélection se fait par identifiant : elle survit au rechargement des listes.
class ChoiceWrap<T> extends StatelessWidget {
  const ChoiceWrap({
    super.key,
    required this.items,
    required this.idOf,
    required this.labelOf,
    required this.selectedId,
    required this.onSelected,
    this.emptyText = 'Aucun élément disponible.',
    this.errorText,
  });

  final List<T> items;
  final String Function(T) idOf;
  final String Function(T) labelOf;
  final String? selectedId;
  final ValueChanged<T> onSelected;
  final String emptyText;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Text(
        emptyText,
        style: AppText.body(13.5, color: AppColors.inkSoft),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final i in items)
              FilterPill(
                label: labelOf(i),
                selected: idOf(i) == selectedId,
                onTap: () => onSelected(i),
              ),
          ],
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              errorText!,
              style: AppText.body(
                12,
                color: AppColors.terracotta,
                weight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

/// Champ cliquable (date, heure) qui ouvre un sélecteur.
class PickerTile extends StatelessWidget {
  const PickerTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.errorText,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppText.body(
            13,
            weight: FontWeight.w700,
            color: AppColors.inkSoft,
          ),
        ),
        const SizedBox(height: 8),
        Panel(
          onTap: onTap,
          radius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          borderColor: errorText != null
              ? AppColors.terracotta
              : AppColors.line,
          child: Row(
            children: [
              Icon(icon, color: AppColors.inkMuted, size: 20),
              const SizedBox(width: 12),
              Expanded(child: Text(value, style: AppText.body(15))),
              const Icon(Icons.expand_more_rounded, color: AppColors.inkMuted),
            ],
          ),
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              errorText!,
              style: AppText.body(
                12,
                color: AppColors.terracotta,
                weight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

/// Bandeau d'erreur (réponse du serveur, conflit…).
class FormErrorBanner extends StatelessWidget {
  const FormErrorBanner(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.terracottaSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.terracotta,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AppText.body(
                13.5,
                weight: FontWeight.w600,
                color: AppColors.terracotta,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Structure commune des formulaires de gestion : barre de titre, contenu
/// défilant, et en bas l'erreur éventuelle + le bouton d'envoi.
class GestionFormScaffold extends StatelessWidget {
  const GestionFormScaffold({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
    required this.submitLabel,
    required this.onSubmit,
    this.loading = false,
    this.error,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final String submitLabel;
  final VoidCallback? onSubmit;
  final bool loading;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: title, subtitle: subtitle),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: children,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (error != null) ...[
              FormErrorBanner(error!),
              const SizedBox(height: 10),
            ],
            PrimaryButton(
              label: submitLabel,
              icon: Icons.check_rounded,
              loading: loading,
              onPressed: onSubmit,
            ),
          ],
        ),
      ),
    );
  }
}

/// Affiche un `AsyncValue` : squelette pendant le chargement, message et
/// bouton « Réessayer » en cas d'erreur.
class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({
    super.key,
    required this.value,
    required this.builder,
    this.onRetry,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return value.when(
      data: builder,
      loading: () => const SkeletonList(count: 4, height: 76),
      error: (e, _) => Column(
        children: [
          EmptyState(
            icon: Icons.cloud_off_rounded,
            title: 'Chargement impossible',
            message: messageErreur(e),
          ),
          if (onRetry != null)
            SecondaryButton(
              label: 'Réessayer',
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
            ),
        ],
      ),
    );
  }
}

/// Message affichable pour une erreur quelconque.
String messageErreur(Object e) =>
    e is GestionException ? e.message : 'Une erreur est survenue. Réessayez.';

/// Valeur d'un `AsyncValue` si disponible, sinon `null`.
T? donnees<T>(AsyncValue<T> v) =>
    v.when(data: (d) => d, loading: () => null, error: (_, __) => null);

/// Boîte de dialogue de confirmation.
Future<bool> confirmerAction(
  BuildContext context, {
  required String titre,
  required String message,
  String confirmer = 'Confirmer',
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titre),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Annuler'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmer),
        ),
      ],
    ),
  );
  return ok ?? false;
}
