import 'package:flutter/material.dart';

/// Unified visual design tokens inspired by warm alabaster, deep petroleum,
/// and muted champagne gold.
class AthrPalette {
  const AthrPalette._();

  // Brand Deep Petroleum
  static const petroleumDeep = Color(0xFF0C262B);
  static const petroleum = Color(0xFF13383F);
  static const petroleumMid = Color(0xFF1D4B52);
  static const petroleumSoft = Color(0xFF2D6068);

  // Light Surfaces (Warm Ivory & Satin Sand)
  static const canvasLight = Color(0xFFF3ECE1);
  static const paperLight = Color(0xFFFAF6EE);
  static const sandCard = Color(0xFFEDE3D3);
  static const sandCardDeep = Color(0xFFE0D2BC);

  // Dark Surfaces (Deep Night Petroleum)
  static const canvasDark = Color(0xFF091A1E);
  static const surfaceDark = Color(0xFF11292E);
  static const elevatedDark = Color(0xFF19383E);
  static const sandDark = Color(0xFF1F4249);

  // Champagne & Antique Gold Accents
  static const gold = Color(0xFFC8A464);
  static const goldLight = Color(0xFFE5CA97);
  static const goldHairline = Color(0xFFD6BE92);
  static const goldDark = Color(0xFF967339);

  // Text Ink
  static const inkLight = Color(0xFF162C30);
  static const inkMutedLight = Color(0xFF546669);
  static const inkDark = Color(0xFFF6EFE2);
  static const inkMutedDark = Color(0xFFBDC8C8);

  // Semantic
  static const success = Color(0xFF2B6F5B);
  static const warning = Color(0xFFB57C2E);
  static const danger = Color(0xFFA6443F);
}

class AthrSpacing {
  const AthrSpacing._();
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
}

class AthrRadius {
  const AthrRadius._();
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
  static const double pill = 999;
}

class AthrDurations {
  const AthrDurations._();
  static const fast = Duration(milliseconds: 140);
  static const medium = Duration(milliseconds: 260);
  static const slow = Duration(milliseconds: 420);
  static const gentlePulse = Duration(milliseconds: 2200);
}

class AthrMotion {
  const AthrMotion._();

  static bool reduce(BuildContext context, {bool userOverride = false}) {
    final platformDisabled =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return platformDisabled || userOverride;
  }

  static Duration duration(
    BuildContext context,
    Duration normal, {
    bool userOverride = false,
  }) =>
      reduce(context, userOverride: userOverride) ? Duration.zero : normal;
}

class AthrTheme {
  const AthrTheme._();

  static ThemeData light({double fontScale = 1.0}) {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AthrPalette.petroleum,
      onPrimary: AthrPalette.inkDark,
      primaryContainer: AthrPalette.petroleumMid,
      onPrimaryContainer: AthrPalette.inkDark,
      secondary: AthrPalette.gold,
      onSecondary: AthrPalette.petroleumDeep,
      secondaryContainer: AthrPalette.sandCard,
      onSecondaryContainer: AthrPalette.inkLight,
      tertiary: AthrPalette.success,
      onTertiary: Colors.white,
      error: AthrPalette.danger,
      onError: Colors.white,
      surface: AthrPalette.paperLight,
      onSurface: AthrPalette.inkLight,
      surfaceContainerHighest: AthrPalette.sandCardDeep,
      onSurfaceVariant: AthrPalette.inkMutedLight,
      outline: AthrPalette.goldHairline,
    );

    return _buildTheme(
      scheme: scheme,
      scaffold: AthrPalette.canvasLight,
      cardColor: AthrPalette.paperLight,
      appBarBg: AthrPalette.petroleumDeep,
      appBarFg: AthrPalette.inkDark,
      fontScale: fontScale,
    );
  }

  static ThemeData dark({double fontScale = 1.0}) {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AthrPalette.goldLight,
      onPrimary: AthrPalette.petroleumDeep,
      primaryContainer: AthrPalette.petroleumMid,
      onPrimaryContainer: AthrPalette.inkDark,
      secondary: AthrPalette.gold,
      onSecondary: AthrPalette.petroleumDeep,
      secondaryContainer: AthrPalette.elevatedDark,
      onSecondaryContainer: AthrPalette.inkDark,
      tertiary: Color(0xFF4BA088),
      onTertiary: AthrPalette.petroleumDeep,
      error: Color(0xFFE07A74),
      onError: AthrPalette.petroleumDeep,
      surface: AthrPalette.surfaceDark,
      onSurface: AthrPalette.inkDark,
      surfaceContainerHighest: AthrPalette.sandDark,
      onSurfaceVariant: AthrPalette.inkMutedDark,
      outline: Color(0xFF3A5A60),
    );

    return _buildTheme(
      scheme: scheme,
      scaffold: AthrPalette.canvasDark,
      cardColor: AthrPalette.surfaceDark,
      appBarBg: AthrPalette.petroleumDeep,
      appBarFg: AthrPalette.inkDark,
      fontScale: fontScale,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme scheme,
    required Color scaffold,
    required Color cardColor,
    required Color appBarBg,
    required Color appBarFg,
    required double fontScale,
  }) {
    final isDark = scheme.brightness == Brightness.dark;
    final bodyColor = scheme.onSurface;
    final mutedColor = scheme.onSurfaceVariant;
    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
      fontFamily: 'Cairo',
      textTheme: TextTheme(
        displaySmall: TextStyle(
          fontFamily: 'Amiri',
          fontWeight: FontWeight.bold,
          fontSize: 28 * fontScale,
          color: bodyColor,
        ),
        headlineSmall: TextStyle(
          fontFamily: 'Amiri',
          fontWeight: FontWeight.bold,
          fontSize: 23 * fontScale,
          color: bodyColor,
        ),
        titleLarge: TextStyle(
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w700,
          fontSize: 19 * fontScale,
          color: bodyColor,
        ),
        titleMedium: TextStyle(
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w700,
          fontSize: 16 * fontScale,
          color: bodyColor,
        ),
        bodyLarge: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 15 * fontScale,
          height: 1.55,
          color: bodyColor,
        ),
        bodyMedium: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 13.5 * fontScale,
          height: 1.45,
          color: bodyColor,
        ),
        bodySmall: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 12 * fontScale,
          color: mutedColor,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: appBarBg,
        foregroundColor: appBarFg,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'Amiri',
          fontSize: 23,
          fontWeight: FontWeight.bold,
          color: isDark ? AthrPalette.goldLight : AthrPalette.inkDark,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AthrRadius.lg),
          side: BorderSide(
            color: scheme.outline.withValues(alpha: isDark ? 0.55 : 0.7),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: isDark ? AthrPalette.gold : AthrPalette.petroleum,
          foregroundColor:
              isDark ? AthrPalette.petroleumDeep : AthrPalette.inkDark,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AthrRadius.md),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor:
              isDark ? AthrPalette.goldLight : AthrPalette.petroleum,
          side: BorderSide(color: scheme.outline),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AthrRadius.md),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AthrPalette.elevatedDark : Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AthrRadius.md),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AthrRadius.md),
          borderSide: BorderSide(color: scheme.outline.withValues(alpha: 0.75)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AthrRadius.md),
          borderSide: BorderSide(color: scheme.secondary, width: 1.5),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AthrRadius.xl),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardColor,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AthrPalette.petroleumDeep,
        contentTextStyle: const TextStyle(
          fontFamily: 'Cairo',
          color: AthrPalette.inkDark,
          fontSize: 13.5,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outline.withValues(alpha: 0.45),
        thickness: 1,
      ),
    );
  }
}
