import 'package:flutter/material.dart';

/// Metallic crimson-red + black identity (PRD §2–§3).
/// Background-only lustre: the gradient lives on the Scaffold background.
/// NEVER apply the lustre animation inside cards, buttons, question
/// containers or dialogs.
class FxTheme {
  static const Color crimson = Color(0xFFC8102E);
  static const Color deepCrimson = Color(0xFF7A0A1C);
  static const Color nearBlack = Color(0xFF0B0B0D);
  static const Color surface = Color(0xFF16161A);
  static const Color metallic = Color(0xFFC9CDD3);

  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: crimson,
      secondary: metallic,
      surface: surface,
      onSurface: Colors.white,
    );
    return ThemeData(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: nearBlack,
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        backgroundColor: nearBlack,
        foregroundColor: Colors.white,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: crimson,
          foregroundColor: Colors.white,
        ),
      ),
      cardTheme: const CardThemeData(color: surface),
    );
  }
}
