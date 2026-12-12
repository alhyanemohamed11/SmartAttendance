import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';
import '../application/admin_providers.dart';

class ReclamationDetailScreen extends ConsumerStatefulWidget {
  const ReclamationDetailScreen({super.key, required this.reclamationId});

  final String reclamationId;

  @override
  ConsumerState<ReclamationDetailScreen> createState() =>
      _ReclamationDetailScreenState();
}

class _ReclamationDetailScreenState
    extends ConsumerState<ReclamationDetailScreen> {
  final _reponse = TextEditingController();

  @override
  void dispose() {
    _reponse.dispose();
    super.dispose();
  }

  bool _enCours = false;
  Future<void> _decider(Reclamation r, ReclamationStatut s) async {
    if (_enCours) return;
    _enCours = true;
    HapticFeedback.mediumImpact();
    final txt = _reponse.text.trim().isEmpty
        ? (s == ReclamationStatut.acceptee
              ? 'Absence justifiée.'
              : 'Justificatif insuffisant.')
        : _reponse.text.trim();
    try {
      await ref
          .read(adminRepositoryProvider)
          .traiterReclamation(r.id, TraiterRequest(decision: s, reponse: txt));
      if (!mounted) return;
      ref.invalidate(reclamationsListeProvider);
      ref.invalidate(dashboardProvider);
      ref.invalidate(journalProvider);
    } catch (e) {
      if (mounted) showToast(context, 'Erreur : $e');
      return;
    } finally {
      _enCours = false;
    }
    if (!mounted) return;
    showToast(
      context,
      s == ReclamationStatut.acceptee
          ? 'Réclamation acceptée · ${r.etudiant.prenom} est notifié(e)'
          : 'Réclamation refusée · ${r.etudiant.prenom} est notifié(e)',
    );
  }

  @override
  Widget build(BuildContext context) {
    final source = ref.watch(reclamationsListeProvider);
    if (source.isLoading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (source.hasError)
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              AppTopBar(title: 'Chargement impossible'),
              Text('${source.error}'),
              TextButton(
                onPressed: () => ref.invalidate(reclamationsListeProvider),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    final list = source.requireValue;
    final matches = list.where((x) => x.id == widget.reclamationId);
    if (matches.isEmpty)
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              AppTopBar(title: 'Réclamation'),
              Text('Réclamation introuvable'),
            ],
          ),
        ),
      );
    final r = matches.first;
    final attente = r.statut == ReclamationStatut.enAttente;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Réclamation',
              subtitle: 'Déposée ${ilYa(r.creeLe)}',
              trailing: StatusChip.reclamation(r.statut),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Panel(
                    child: Row(
                      children: [
                        InitialsAvatar(
                          initiales: r.etudiant.initiales,
                          index: r.etudiant.avatarIndex,
                          size: 52,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.etudiant.nomComplet,
                                style: AppText.display(19),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${r.etudiant.matricule} · ${r.etudiant.groupe}',
                                style: AppText.mono(11.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SectionTitle('Absence contestée'),
                  Panel(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: Column(
                      children: [
                        InfoRow(
                          icon: Icons.menu_book_rounded,
                          label: 'Module',
                          value: r.module,
                        ),
                        const Divider(height: 1),
                        InfoRow(
                          icon: Icons.event_rounded,
                          label: 'Date',
                          value:
                              '${jourLong(r.dateAbsence)} · ${heure(r.dateAbsence)}',
                        ),
                        const Divider(height: 1),
                        InfoRow(
                          icon: modeIcon(r.mode),
                          label: 'Détection',
                          value: r.mode == AppelMode.visage
                              ? 'Visage'
                              : 'Appel manuel',
                        ),
                        if (r.distance != null) ...[
                          const Divider(height: 1),
                          InfoRow(
                            icon: Icons.straighten_rounded,
                            label: 'Distance IA',
                            value:
                                'd = ${r.distance!.toStringAsFixed(2)} (> seuil)',
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SectionTitle('Motif'),
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StatusChip(
                          label: r.motif,
                          fg: AppColors.majorelle,
                          bg: AppColors.majorelleSoft,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          r.description,
                          style: AppText.body(15, height: 1.45),
                        ),
                      ],
                    ),
                  ),
                  if (r.justificatif != null) ...[
                    const SizedBox(height: 12),
                    _JustificatifPreview(nom: r.justificatif!),
                  ],
                  if (r.distance != null) ...[
                    const SizedBox(height: 12),
                    const InfoBanner(
                      icon: Icons.lightbulb_rounded,
                      color: AppColors.saffronDark,
                      background: AppColors.saffronSoft,
                      text: 'Distance proche du seuil : un faux négatif est possible (lunettes, angle, éclairage).',
                    ),
                  ],
                  if (attente) ...[
                    const SectionTitle('Votre réponse'),
                    AppTextField(
                      label: 'Message à l\'étudiant (optionnel)',
                      controller: _reponse,
                      hint: 'Ex. : certificat valide, absence justifiée.',
                      maxLines: 3,
                    ),
                  ] else ...[
                    const SectionTitle('Décision'),
                    InfoBanner(
                      icon: r.statut == ReclamationStatut.acceptee
                          ? Icons.check_circle_rounded
                          : Icons.cancel_rounded,
                      color: r.statut == ReclamationStatut.acceptee
                          ? AppColors.palm
                          : AppColors.terracotta,
                      background: r.statut == ReclamationStatut.acceptee
                          ? AppColors.palmSoft
                          : AppColors.terracottaSoft,
                      text: r.reponse ?? '',
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: attente
          ? BottomActionBar(
              child: Row(
                children: [
                  Expanded(
                    child: SecondaryButton(
                      label: 'Refuser',
                      icon: Icons.close_rounded,
                      color: AppColors.terracotta,
                      onPressed: () => _decider(r, ReclamationStatut.refusee),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PrimaryButton(
                      label: 'Accepter',
                      icon: Icons.check_rounded,
                      color: AppColors.palm,
                      onPressed: () => _decider(r, ReclamationStatut.acceptee),
                    ),
                  ),
                ],
              ),
            )
          : null,
    );
  }
}

class _JustificatifPreview extends StatelessWidget {
  const _JustificatifPreview({required this.nom});

  final String nom;

  @override
  Widget build(BuildContext context) {
    final pdf = nom.endsWith('.pdf');
    return Panel(
      onTap: () => showToast(
        context,
        'Aperçu du justificatif : semaine 5.',
        icon: Icons.visibility_outlined,
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 68,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.sand,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final w in const [1.0, 0.8, 0.9, 0.6, 0.75])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: FractionallySizedBox(
                      widthFactor: w,
                      child: Container(
                        height: 3,
                        color: AppColors.inkMuted.fade(0.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nom,
                  style: AppText.mono(
                    13,
                    color: AppColors.ink,
                    weight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  pdf ? 'Document PDF · 248 Ko' : 'Image JPEG · 1,2 Mo',
                  style: AppText.body(12.5, color: AppColors.inkSoft),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.open_in_new_rounded,
            color: AppColors.majorelle,
            size: 20,
          ),
        ],
      ),
    );
  }
}
