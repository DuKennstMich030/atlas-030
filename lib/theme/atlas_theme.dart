import 'package:flutter/material.dart';

abstract final class AtlasColors {
  static const background = Color(0xFF070B14);
  static const surface = Color(0xFF0E1629);
  static const surfaceRaised = Color(0xFF18283F);
  static const border = Color(0xFF2C4159);
  static const accent = Color(0xFF38BDF8);
  static const text = Color(0xFFF3F2EC);
  static const muted = Color(0xFF9AA9A9);
}

/// Signature accent of a launcher world theme.
Color atlasWorldThemeAccent(String theme) => switch (theme) {
      'Neon-Hafen bei Nacht' => const Color(0xFF00F0FF),
      'Korallenbucht-Lagune' => const Color(0xFF1DE9B6),
      'Südkap-Sturm' => const Color(0xFF40C4FF),
      _ => const Color(0xFFFF9E2C),
    };

abstract final class AtlasTheme {
  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: AtlasColors.accent,
      brightness: Brightness.dark,
      surface: AtlasColors.surface,
    ).copyWith(primary: AtlasColors.accent, onPrimary: AtlasColors.background);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AtlasColors.background,
      fontFamily: 'Roboto',
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: AtlasColors.text,
          fontSize: 28,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
        titleLarge: TextStyle(
          color: AtlasColors.text,
          fontWeight: FontWeight.w700,
        ),
        bodyMedium: TextStyle(color: AtlasColors.muted, height: 1.4),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AtlasColors.surface,
        hintStyle: const TextStyle(color: AtlasColors.muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AtlasColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AtlasColors.accent),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AtlasColors.surface,
        indicatorColor: AtlasColors.surfaceRaised,
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ),
      dividerColor: AtlasColors.border,
    );
  }
}
