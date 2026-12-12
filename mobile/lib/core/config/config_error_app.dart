import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Écran affiché si Firebase n'est pas configuré (fichier
/// `google-services.json` absent). Évite un écran blanc et guide l'utilisateur.
class ConfigErrorApp extends StatelessWidget {
  const ConfigErrorApp({super.key, required this.details});

  final String details;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SmartAttendance',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.cloud_off_rounded, size: 48),
                const SizedBox(height: 16),
                Text(
                  'Firebase n\u2019est pas configur\u00e9',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Ajoutez le fichier android/app/google-services.json '
                  '(voir docs/SETUP_FIREBASE.md), puis relancez l\u2019application.\n\n'
                  'Pour utiliser les donn\u00e9es fictives (sans Firebase ni serveur), '
                  'lancez simplement : flutter run',
                ),
                const SizedBox(height: 16),
                Text(
                  details,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
