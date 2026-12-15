
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/config_error_app.dart';
import 'core/config/firebase_bootstrap.dart';
import 'core/config/server_config.dart';
import 'core/theme/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Charger l'adresse du serveur enregistrée.
  await ServerConfig.init();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.sand,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  // Firebase (identité). Ignoré en mode USE_MOCK.
  final firebaseError = await FirebaseBootstrap.init();

  if (firebaseError != null) {
    runApp(ConfigErrorApp(details: firebaseError));
    return;
  }

  runApp(const ProviderScope(child: SmartAttendanceApp()));
}
