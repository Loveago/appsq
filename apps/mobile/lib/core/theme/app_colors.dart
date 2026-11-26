import 'package:flutter/material.dart';

class AppColors {
  // Editorial Calm & Tactile Precision — Refined Obsidian & Graphite (Dark)
  static const Color darkBackground = Color(0xFF0A0A0C);
  static const Color darkSurface = Color(0xFF121316);
  static const Color darkSurfaceSubtle = Color(0xFF17181C);
  static const Color darkSurfaceElevated = Color(0xFF1E2026);
  static const Color darkBorder = Color(0x14FFFFFF); // 8% hairline border
  static const Color darkBorderHighlight = Color(0x21FFFFFF); // 13% subtle edge
  static const Color darkGridLine = Color(0x08FFFFFF);

  // Restrained Hardware & Semantic Accents (Linear / Things 3 / Craft inspired)
  static const Color phosphorCyan = Color(0xFF5EA8E6); // Calm editorial sky
  static const Color matrixEmerald = Color(0xFF2EA97C); // Muted botanical emerald
  static const Color laserViolet = Color(0xFF7C86E8); // Soft periwinkle indigo
  static const Color amberFilament = Color(0xFFD99B26); // Warm brass ochre
  static const Color solarOrange = Color(0xFFE06D44); // Terracotta

  // Typography Colors (Dark — Low-glare editorial off-white & cool-warm slate)
  static const Color darkTextPrimary = Color(0xFFF3F4F6);
  static const Color darkTextSecondary = Color(0xFF9CA0AB);
  static const Color darkTextMuted = Color(0xFF666A75);
  static const Color darkTextTerminal = Color(0xFF8B95F2);

  // Warm Editorial Paper & Stone Palette (Light)
  static const Color background = Color(0xFFFAF9F6);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF3F2EE);
  static const Color surfaceBorder = Color(0xFFE6E4DD);
  static const Color textPrimary = Color(0xFF121316);
  static const Color textSecondary = Color(0xFF525660);
  static const Color textMuted = Color(0xFF8A8E99);

  // Signature Editorial Indigo Accent
  static const Color primary = Color(0xFF5E6AD2);
  static const Color primaryDark = Color(0xFF4B56B8);
  static const Color primaryLight = Color(0xFFEEF0FC);

  // Harmonized Secondary Accents
  static const Color electricViolet = Color(0xFF7B85E6);
  static const Color quantumCyan = Color(0xFF4A9AD4);
  static const Color emerald = Color(0xFF289E72);
  static const Color emeraldGlow = Color(0x24289E72);
  static const Color amber = Color(0xFFD9901A);
  static const Color rose = Color(0xFFDC3E55);

  // Tactile Matte Gradients (Zero neon rainbow clutter)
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

  static const LinearGradient neuralHeroGradient = LinearGradient(
    colors: [Color(0xFF171923), Color(0xFF13141B), Color(0xFF111216)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient cyberHoloGradient = LinearGradient(
    colors: [Color(0x185E6AD2), Color(0x0C5E6AD2), Color(0x00121316)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Status & Utility
  static const Color danger = Color(0xFFDC3E55);
  static const Color error = Color(0xFFDC3E55);
  static const Color warning = Color(0xFFD9901A);
  static const Color info = Color(0xFF5EA8E6);

  // Quick Capture Pill Theming (Muted, tactile tones)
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
}
