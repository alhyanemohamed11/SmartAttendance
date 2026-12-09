import 'package:flutter/material.dart';

/// Palette « Majorelle » : inspirée du Jardin Majorelle de Marrakech.
/// Fond sable chaud, bleu Majorelle, safran, terre cuite et vert palmier.
class AppColors {
  AppColors._();

  // Surfaces
  static const Color sand = Color(0xFFF5F0E8);
  static const Color paper = Color(0xFFFFFCF7);
  static const Color line = Color(0xFFE6DFD3);

  // Texte
  static const Color ink = Color(0xFF16171D);
  static const Color inkSoft = Color(0xFF55576A);
  static const Color inkMuted = Color(0xFF9A9AA8);

  // Marque
  static const Color majorelle = Color(0xFF2343C8);
  static const Color majorelleDeep = Color(0xFF14267A);
  static const Color majorelleSoft = Color(0xFFE4E8FA);
  static const Color saffron = Color(0xFFF2A900);
  static const Color saffronSoft = Color(0xFFFCEFC9);
  static const Color saffronDark = Color(0xFFA87000);

  // Statuts
  static const Color palm = Color(0xFF2C7A57);
  static const Color palmSoft = Color(0xFFDDEFE5);
  static const Color palmBright = Color(0xFF5BE0A0);
  static const Color terracotta = Color(0xFFC8553D);
  static const Color terracottaSoft = Color(0xFFF7E2DA);
  static const Color slate = Color(0xFF6B6F80);
  static const Color slateSoft = Color(0xFFEAEAEE);

  /// Couleurs douces pour les avatars à initiales.
  static const List<Color> avatarPalette = [
    Color(0xFFF6C9A8),
    Color(0xFFBFD7EA),
    Color(0xFFD9CBF2),
    Color(0xFFC8E4CF),
    Color(0xFFF3D7A1),
    Color(0xFFF2B8B0),
    Color(0xFFCFE3E1),
    Color(0xFFE6D3BC),
  ];
}

extension Fade on Color {
  /// Version transparente d'une couleur (compatible toutes versions de Flutter).
  Color fade(double opacity) =>
      withAlpha((opacity.clamp(0.0, 1.0) * 255).round());
}
