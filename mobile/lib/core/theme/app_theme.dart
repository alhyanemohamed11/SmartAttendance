import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_text.dart';

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final base = ThemeData(useMaterial3: true, brightness: Brightness.light);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.majorelle,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.majorelle,
          onPrimary: Colors.white,
          secondary: AppColors.saffron,
          onSecondary: AppColors.ink,
          error: AppColors.terracotta,
          surface: AppColors.paper,
          onSurface: AppColors.ink,
        );

    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
    );
    const buttonText = TextStyle(
      fontFamily: AppText.sans,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    );

    return base.copyWith(
      // Police par défaut de toute l'application
      textTheme: base.textTheme.apply(
        fontFamily: AppText.sans,
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
      ),
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.sand,
      canvasColor: AppColors.sand,
      dividerColor: AppColors.line,
      splashFactory: InkRipple.splashFactory,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.majorelle,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.line,
          disabledForegroundColor: AppColors.inkMuted,
          minimumSize: const Size(64, 54),
          shape: buttonShape,
          textStyle: buttonText,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          minimumSize: const Size(64, 54),
          side: const BorderSide(color: AppColors.line, width: 1.4),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.majorelle,
          textStyle: const TextStyle(
            fontFamily: AppText.sans,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: const TextStyle(
          fontFamily: AppText.sans,
          color: AppColors.paper,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
