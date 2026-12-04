import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  /// Monospace metadata / timestamp / counter style using JetBrains Mono
  /// with tabular figures.
  static TextStyle monoStyle(
    BuildContext context, {
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
  }) {
    final palette = AppColors.of(context);
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? palette.textSecondary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static ThemeData get darkTheme => _buildTheme(AppColorPalette.dark);

  static ThemeData get lightTheme => _buildTheme(AppColorPalette.light);

  static ThemeData _buildTheme(AppColorPalette palette) {
    final isDark = palette.isDark;
    final baseTheme = isDark ? ThemeData.dark() : ThemeData.light();
    final textTheme = GoogleFonts.interTextTheme(baseTheme.textTheme);

    return ThemeData(
      useMaterial3: true,
      brightness: palette.brightness,
      scaffoldBackgroundColor: palette.background,
      primaryColor: palette.accent,
      splashColor: palette.accent.withValues(alpha: 0.08),
      highlightColor: palette.accent.withValues(alpha: 0.04),
      colorScheme: ColorScheme(
        brightness: palette.brightness,
        primary: palette.accent,
        onPrimary: Colors.white,
        secondary: isDark ? AppColors.electricViolet : palette.accent,
        onSecondary: Colors.white,
        tertiary: palette.success,
        onTertiary: Colors.white,
        error: palette.danger,
        onError: Colors.white,
        surface: palette.surface,
        onSurface: palette.textPrimary,
        surfaceContainerHighest: palette.surfaceElevated,
        outline: palette.border,
      ),
      textTheme: textTheme.copyWith(
        // Display / Screen Title: 28px, w700, -0.8 letter-spacing, 1.15 line-height
        displayLarge: textTheme.displayLarge?.copyWith(
          fontSize: 28,
          height: 1.15,
          color: palette.textPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
        ),
        headlineMedium: textTheme.headlineMedium?.copyWith(
          fontSize: 28,
          height: 1.15,
          color: palette.textPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(
          fontSize: 22,
          height: 1.25,
          color: palette.textPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        // Card Title: 16px, w600, -0.2 letter-spacing
        titleMedium: textTheme.titleMedium?.copyWith(
          fontSize: 16,
          height: 1.35,
          color: palette.textPrimary,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        // Body / Note Prose: 15px, w400, 1.55 line-height
        bodyLarge: textTheme.bodyLarge?.copyWith(
          fontSize: 15,
          color: palette.textPrimary,
          fontWeight: FontWeight.w400,
          height: 1.55,
          letterSpacing: -0.1,
        ),
        bodyMedium: textTheme.bodyMedium?.copyWith(
          fontSize: 14,
          color: palette.textSecondary,
          fontWeight: FontWeight.w400,
          height: 1.5,
          letterSpacing: -0.1,
        ),
        bodySmall: textTheme.bodySmall?.copyWith(
          fontSize: 12,
          color: palette.textMuted,
          fontWeight: FontWeight.w400,
          height: 1.4,
        ),
        // Section Header: 13px, w600, +0.6 letter-spacing
        labelSmall: textTheme.labelSmall?.copyWith(
          fontSize: 12,
          color: palette.textMuted,
          letterSpacing: 0.6,
          fontWeight: FontWeight.w600,
        ),
        labelMedium: textTheme.labelMedium?.copyWith(
          fontSize: 13,
          color: palette.textMuted,
          letterSpacing: 0.6,
          fontWeight: FontWeight.w600,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle:
            isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 1,
        space: 1,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor:
            isDark ? palette.surfaceElevated : palette.textPrimary,
        contentTextStyle: TextStyle(
          color: isDark ? palette.textPrimary : Colors.white,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceElevated,
        hintStyle: TextStyle(color: palette.textMuted, fontSize: 14.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.accent, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
      ),
    );
  }
}
