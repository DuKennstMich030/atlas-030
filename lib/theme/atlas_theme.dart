import 'package:material_ui/material_ui.dart';

/// Height of the opaque bottom navigation, above the system inset.
const kBottomNavHeight = 64.0;

/// Scroll clearance above the system inset so the last item never hides
/// behind the bottom navigation.
const kBottomNavClearance = 84.0;

/// Bottom scroll padding of every tab: `paddingOf(context).bottom + 84`.
double atlasNavScrollPadding(BuildContext context) =>
    MediaQuery.paddingOf(context).bottom + kBottomNavClearance;

abstract final class AtlasColors {
  static const background = Color(0xFF070709);
  static const surface = Color(0xFF14080C);
  static const glass = Color(0xEB14080C);
  static const panel = Color(0xF214080C);
  static const scrim = Color(0xE0070709);
  static const surfaceRaised = Color(0xFF291920);
  static const border = Color(0x1FFFFFFF);
  static const accent = Color(0xFFE8C15E);
  static const radar = Color(0xFF14D4EC);
  static const text = Color(0xFFF4F1EA);
  static const muted = Color(0xFFA99EA3);

  /// Pitch-obsidian of the opaque bottom navigation.
  static const navObsidian = Color(0xFF070609);

  /// 1 px top border of the bottom navigation.
  static const navBorder = Color(0xFF2A2218);
}

abstract final class AtlasTheme {
  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: AtlasColors.accent,
      brightness: Brightness.dark,
      surface: AtlasColors.surface,
    ).copyWith(
      primary: AtlasColors.accent,
      onPrimary: AtlasColors.background,
      onSurface: AtlasColors.text,
      onSurfaceVariant: AtlasColors.muted,
      surfaceContainerLow: AtlasColors.surface,
      secondaryContainer: AtlasColors.surfaceRaised,
      onSecondaryContainer: AtlasColors.accent,
      outlineVariant: AtlasColors.border,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AtlasColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AtlasColors.background,
        foregroundColor: AtlasColors.text,
        scrolledUnderElevation: 0,
      ),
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
      dividerColor: AtlasColors.border,
    );
  }
}
