import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';
import '../application/etudiant_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(mesNotificationsProvider);
    if (asyncData.isLoading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (asyncData.hasError)
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => ref.invalidate(mesNotificationsProvider),
            child: const Text('Erreur de chargement — Réessayer'),
          ),
        ),
      );
    final list = asyncData.requireValue;
    final nonLues = list.where((n) => !n.lue).length;
    Future<void> lire(String? id) async {
      try {
        final repo = ref.read(etudiantRepositoryProvider);
        if (id == null) {
          await repo.toutMarquerLu();
        } else {
          await repo.marquerLue(id);
        }
        if (!context.mounted) return;
        ref.invalidate(mesNotificationsProvider);
        ref.invalidate(accueilEtudiantProvider);
      } catch (e) {
        if (context.mounted)
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('Action impossible : $e')));
      }
    }

    final now = DateTime.now();

    final aujourdhui = list
        .where((n) => now.difference(n.date).inHours < 24)
        .toList();
    final semaine = list.where((n) {
      final h = now.difference(n.date).inHours;
      return h >= 24 && h < 24 * 7;
    }).toList();
    final ancien = list
        .where((n) => now.difference(n.date).inHours >= 24 * 7)
        .toList();

    List<Widget> section(String titre, List<AppNotification> items) => [
      if (items.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 10),
          child: Text(titre, style: AppText.eyebrow()),
        ),
        for (final n in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _NotifTile(notif: n, onTap: () => lire(n.id)),
          ),
      ],
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 130),
          children: [
            PageTitle(
              eyebrow: nonLues == 0
                  ? 'Tout est lu'
                  : '$nonLues non lue${nonLues > 1 ? 's' : ''}',
              title: 'Notifications',
              trailing: nonLues == 0
                  ? null
                  : TextButton(
                      onPressed: () => lire(null),
                      child: const Text('Tout lire'),
                    ),
            ),
            if (list.isEmpty)
              const EmptyState(
                icon: Icons.notifications_off_outlined,
                title: 'Aucune notification',
                message: 'Vous serez prévenu(e) ici des absences et des réponses à vos réclamations.',
              ),
            ...section('AUJOURD\'HUI', aujourdhui),
            ...section('CETTE SEMAINE', semaine),
            ...section('PLUS ANCIEN', ancien),
          ],
        ),
      ),
    );
  }
}

class _NotifTile extends StatelessWidget {
  const _NotifTile({required this.notif, required this.onTap});

  final AppNotification notif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, color, bg) = switch (notif.type) {
      NotifType.absence => (
        Icons.event_busy_rounded,
        AppColors.terracotta,
        AppColors.terracottaSoft,
      ),
      NotifType.reclamation => (
        Icons.mark_email_read_outlined,
        AppColors.palm,
        AppColors.palmSoft,
      ),
      NotifType.rappel => (
        Icons.alarm_rounded,
        AppColors.saffronDark,
        AppColors.saffronSoft,
      ),
      NotifType.systeme => (
        Icons.verified_user_outlined,
        AppColors.majorelle,
        AppColors.majorelleSoft,
      ),
    };
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      color: notif.lue ? AppColors.paper : Colors.white,
      borderColor: notif.lue ? AppColors.line : AppColors.majorelle.fade(0.35),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        notif.titre,
                        style: AppText.body(
                          14.5,
                          weight: notif.lue ? FontWeight.w600 : FontWeight.w800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      ilYa(notif.date),
                      style: AppText.mono(10.5, color: AppColors.inkMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  notif.message,
                  style: AppText.body(
                    13,
                    color: AppColors.inkSoft,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          if (!notif.lue) ...[
            const SizedBox(width: 8),
            Container(
              width: 9,
              height: 9,
              margin: const EdgeInsets.only(top: 6),
              decoration: const BoxDecoration(
                color: AppColors.majorelle,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
