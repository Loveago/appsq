import 'package:flutter/material.dart';

/// Adaptive color palette resolved from the current [Brightness].
///
/// Use `AppColors.of(context)` in feature screens and widgets to ensure
/// automatic parity between **Refined Obsidian** (Dark) and
/// **Warm Editorial Paper** (Light).
@immutable
class AppColorPalette {
  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color borderHighlight;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentMuted;
  final Color success;
  final Color warning;
  final Color danger;

  const AppColorPalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.borderHighlight,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentMuted,
    required this.success,
    required this.warning,
    required this.danger,
  });

  bool get isDark => brightness == Brightness.dark;

  /// Shorthand alias for [background].
  Color get bg => background;

  static const AppColorPalette dark = AppColorPalette(
    brightness: Brightness.dark,
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    surfaceElevated: AppColors.darkSurfaceElevated,
    border: AppColors.darkBorder,
    borderHighlight: AppColors.darkBorderHighlight,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textMuted: AppColors.darkTextMuted,
    accent: AppColors.darkAccent,
    accentMuted: Color(0x245E6AD2),
    success: AppColors.darkSuccess,
    warning: AppColors.darkWarning,
    danger: AppColors.darkDanger,
  );

  static const AppColorPalette light = AppColorPalette(
    brightness: Brightness.light,
    background: AppColors.background,
    surface: AppColors.surface,
    surfaceElevated: AppColors.surfaceSubtle,
    border: AppColors.surfaceBorder,
    borderHighlight: Color(0x2118181B),
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textMuted: AppColors.textMuted,
    accent: AppColors.lightAccent,
    accentMuted: Color(0x184F46E5),
    success: AppColors.lightSuccess,
    warning: AppColors.lightWarning,
    danger: AppColors.lightDanger,
  );
}

class AppColors {
  AppColors._();

  // ---------------------------------------------------------------------------
  // Adaptive Resolvers
  // ---------------------------------------------------------------------------

  /// Returns the active [AppColorPalette] for the current [BuildContext] theme.
  static AppColorPalette of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? AppColorPalette.dark
        : AppColorPalette.light;
  }

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color bg(BuildContext context) => of(context).background;
  static Color surfaceOf(BuildContext context) => of(context).surface;
  static Color surfaceElevatedOf(BuildContext context) =>
      of(context).surfaceElevated;
  static Color borderOf(BuildContext context) => of(context).border;
  static Color textPrimaryOf(BuildContext context) => of(context).textPrimary;
  static Color textSecondaryOf(BuildContext context) =>
      of(context).textSecondary;
  static Color textMutedOf(BuildContext context) => of(context).textMuted;
  static Color accentOf(BuildContext context) => of(context).accent;
  static Color successOf(BuildContext context) => of(context).success;
  static Color warningOf(BuildContext context) => of(context).warning;
  static Color dangerOf(BuildContext context) => of(context).danger;

  // ---------------------------------------------------------------------------
  // Refined Obsidian Palette (Dark)
  // ---------------------------------------------------------------------------
  static const Color darkBackground = Color(0xFF0A0A0C);
  static const Color darkSurface = Color(0xFF121316);
  static const Color darkSurfaceSubtle = Color(0xFF17181C);
  static const Color darkSurfaceElevated = Color(0xFF191B20);
  static const Color darkBorder = Color(0x14FFFFFF); // #FFFFFF at 8%
  static const Color darkBorderHighlight = Color(0x21FFFFFF); // #FFFFFF at 13%
  static const Color darkGridLine = Color(0x08FFFFFF);

  static const Color darkTextPrimary = Color(0xFFF3F4F6);
  static const Color darkTextSecondary = Color(0xFF9CA0AB);
  static const Color darkTextMuted = Color(0xFF666A75);

  static const Color darkAccent = Color(0xFF5E6AD2);
  static const Color darkSuccess = Color(0xFF2E9E6B);
  static const Color darkWarning = Color(0xFFD99B26);
  static const Color darkDanger = Color(0xFFDC4C4C);

  // ---------------------------------------------------------------------------
  // Warm Editorial Paper Palette (Light)
  // ---------------------------------------------------------------------------
  static const Color background = Color(0xFFFAF9F6);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF3F2EE);
  static const Color surfaceElevated = Color(0xFFF3F2EE);
  static const Color surfaceBorder = Color(0x1418181B); // #18181B at 8%

  static const Color textPrimary = Color(0xFF18181B);
  static const Color textSecondary = Color(0xFF52525B);
  static const Color textMuted = Color(0xFFA1A1AA);

  static const Color lightAccent = Color(0xFF4F46E5);
  static const Color lightSuccess = Color(0xFF16A34A);
  static const Color lightWarning = Color(0xFFD97706);
  static const Color lightDanger = Color(0xFFDC2626);

  // ---------------------------------------------------------------------------
  // Signature Editorial Indigo & Semantic Accents
  // ---------------------------------------------------------------------------
  static const Color primary = Color(0xFF5E6AD2);
  static const Color primaryDark = Color(0xFF4F46E5);
  static const Color primaryLight = Color(0xFFEEF0FC);

  static const Color sky = Color(0xFF5EA8E6);
  static const Color emerald = Color(0xFF2E9E6B);
  static const Color emeraldGlow = Color(0x242E9E6B);
  static const Color amber = Color(0xFFD99B26);
  static const Color terracotta = Color(0xFFE06D44);
  static const Color rose = Color(0xFFDC4C4C);
  static const Color electricViolet = Color(0xFF7B85E6);
  static const Color quantumCyan = Color(0xFF4A9AD4);

  // Status & Utility
  static const Color success = Color(0xFF2E9E6B);
  static const Color danger = Color(0xFFDC4C4C);
  static const Color error = Color(0xFFDC4C4C);
  static const Color warning = Color(0xFFD99B26);
  static const Color info = Color(0xFF5EA8E6);

  // ---------------------------------------------------------------------------
  // Tactile Matte Gradients (Zero neon rainbow clutter)
  // ---------------------------------------------------------------------------
  static const LinearGradient proGradient = LinearGradient(
    colors: [Color(0xFF6B77E0), Color(0xFF5560C9), Color(0xFF4650B2)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF6874DC), Color(0xFF535EC4)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient obsidianCardGradient = LinearGradient(
    colors: [Color(0xFF15161B), Color(0xFF111216)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  // ---------------------------------------------------------------------------
  // Quick Capture Pill Theming (Muted, tactile tones)
  // ---------------------------------------------------------------------------
  static const Color pillWriteBgLight = Color(0xFFECF8F2);
  static const Color pillWriteTextLight = Color(0xFF1F825C);
  static const Color pillWriteBgDark = Color(0xFF12231D);
  static const Color pillWriteTextDark = Color(0xFF47B88B);

  static const Color pillVoiceBgLight = Color(0xFFEEF0FC);
  static const Color pillVoiceTextLight = Color(0xFF535EC4);
  static const Color pillVoiceBgDark = Color(0xFF191C2E);
  static const Color pillVoiceTextDark = Color(0xFF8B95F2);

  static const Color pillScanBgLight = Color(0xFFFCF5E8);
  static const Color pillScanTextLight = Color(0xFFB87414);
  static const Color pillScanBgDark = Color(0xFF241D11);
  static const Color pillScanTextDark = Color(0xFFE5A93C);

  static const Color pillPhotoBgLight = Color(0xFFEBF4FC);
  static const Color pillPhotoTextLight = Color(0xFF2B76B0);
  static const Color pillPhotoBgDark = Color(0xFF131F2B);
  static const Color pillPhotoTextDark = Color(0xFF6BB0E8);

  static const Color pillListBgLight = Color(0xFFFCEEF2);
  static const Color pillListTextLight = Color(0xFFB83253);
  static const Color pillListBgDark = Color(0xFF26151C);
  static const Color pillListTextDark = Color(0xFFE66A88);

  // ---------------------------------------------------------------------------
  // Deprecated Legacy Cyberpunk Aliases (Remove after Wave 2 migration)
  // ---------------------------------------------------------------------------
  @Deprecated('Use AppColors.sky or AppColors.of(context).accent instead.')
  static const Color phosphorCyan = Color(0xFF5EA8E6);

  @Deprecated('Use AppColors.of(context).success or AppColors.emerald instead.')
  static const Color matrixEmerald = Color(0xFF2E9E6B);

  @Deprecated('Use AppColors.of(context).accent or AppColors.electricViolet instead.')
  static const Color laserViolet = Color(0xFF7C86E8);

  @Deprecated('Use AppColors.of(context).warning or AppColors.amber instead.')
  static const Color amberFilament = Color(0xFFD99B26);

  @Deprecated('Use AppColors.terracotta instead.')
  static const Color solarOrange = Color(0xFFE06D44);

  @Deprecated('Use AppColors.of(context).accent instead.')
  static const Color darkTextTerminal = Color(0xFF8B95F2);

  @Deprecated('Use solid AppColors.of(context).surface instead.')
  static const LinearGradient neuralHeroGradient = LinearGradient(
    colors: [Color(0xFF171923), Color(0xFF13141B), Color(0xFF111216)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  @Deprecated('Use solid AppColors.of(context).surfaceElevated instead.')
  static const LinearGradient cyberHoloGradient = LinearGradient(
    colors: [Color(0x185E6AD2), Color(0x0C5E6AD2), Color(0x00121316)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
