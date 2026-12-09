import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Typographie (polices intégrées dans assets/fonts, aucune connexion requise) :
/// - Fraunces (serif éditoriale) pour les titres.
/// - DM Sans pour le texte courant.
/// - JetBrains Mono pour les données techniques (heures, scores, matricules).
class AppText {
  AppText._();

  static const String serif = 'Fraunces';
  static const String sans = 'DMSans';
  static const String monoFamily = 'JetBrainsMono';

  static TextStyle display(
    double size, {
    Color color = AppColors.ink,
    FontWeight weight = FontWeight.w600,
  }) =>
      TextStyle(
        fontFamily: serif,
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.08,
        letterSpacing: -0.4,
      );

  static TextStyle body(
    double size, {
    Color color = AppColors.ink,
    FontWeight weight = FontWeight.w500,
    double? height,
  }) =>
      TextStyle(
        fontFamily: sans,
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
      );

  static TextStyle mono(
    double size, {
    Color color = AppColors.inkSoft,
    FontWeight weight = FontWeight.w500,
  }) =>
      TextStyle(
        fontFamily: monoFamily,
        fontSize: size,
        fontWeight: weight,
        color: color,
      );

  static TextStyle eyebrow({Color color = AppColors.inkMuted}) => TextStyle(
        fontFamily: monoFamily,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: color,
        letterSpacing: 1.4,
      );
}
