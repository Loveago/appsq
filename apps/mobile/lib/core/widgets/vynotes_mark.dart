import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Custom-painted **Folded Folio** brand mark for VyNotes.
///
/// Renders a tactile warm-alabaster folio sheet with a folded top-right corner,
/// three minimal typographic ink-lines, and a vertical Editorial Indigo bookmark
/// ribbon accent.
class VyNotesMark extends StatelessWidget {
  final double size;
  final bool showContainer;

  const VyNotesMark({
    super.key,
    this.size = 48,
    this.showContainer = true,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);

    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _FoldedFolioPainter(
            showContainer: showContainer,
            isDark: palette.isDark,
            accentColor: palette.accent,
          ),
        ),
      ),
    );
  }
}

class _FoldedFolioPainter extends CustomPainter {
  final bool showContainer;
  final bool isDark;
  final Color accentColor;

  const _FoldedFolioPainter({
    required this.showContainer,
    required this.isDark,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;

    if (showContainer) {
      final outerRect = Offset.zero & Size(s, s);
      final rrect = RRect.fromRectAndRadius(
        outerRect,
        Radius.circular(s * 0.24),
      );

      final bgPaint = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF14161D), Color(0xFF0A0A0C)],
        ).createShader(outerRect);
      canvas.drawRRect(rrect, bgPaint);

      // Subtle top-edge specular highlight
      final borderPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s * 0.02).clamp(0.8, 2.0)
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.14)
            : const Color(0xFF18181B).withValues(alpha: 0.16);
      canvas.drawRRect(rrect.deflate(0.5), borderPaint);
    }

    // Folio sheet bounds
    final padX = showContainer ? s * 0.25 : s * 0.12;
    final padTop = showContainer ? s * 0.19 : s * 0.06;
    final padBottom = showContainer ? s * 0.19 : s * 0.06;

    final left = padX;
    final right = s - padX;
    final top = padTop;
    final bottom = s - padBottom;
    final sheetWidth = right - left;
    final foldSize = sheetWidth * 0.30;
    final cornerRadius = s * 0.045;

    // Warm alabaster folio body with folded top-right corner
    final sheetPath = Path()
      ..moveTo(left + cornerRadius, top)
      ..lineTo(right - foldSize, top)
      ..lineTo(right, top + foldSize)
      ..lineTo(right, bottom - cornerRadius)
      ..quadraticBezierTo(right, bottom, right - cornerRadius, bottom)
      ..lineTo(left + cornerRadius, bottom)
      ..quadraticBezierTo(left, bottom, left, bottom - cornerRadius)
      ..lineTo(left, top + cornerRadius)
      ..quadraticBezierTo(left, top, left + cornerRadius, top)
      ..close();

    final sheetPaint = Paint()..color = const Color(0xFFFAF9F6);
    canvas.drawPath(sheetPath, sheetPaint);

    // Crisp outline for light-mode containerless usage
    if (!showContainer) {
      final outlinePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s * 0.02).clamp(0.8, 1.5)
        ..color = const Color(0x1F18181B);
      canvas.drawPath(sheetPath, outlinePaint);
    }

    // Folded corner flap
    final flapPath = Path()
      ..moveTo(right - foldSize, top)
      ..lineTo(right - foldSize, top + foldSize - cornerRadius * 0.35)
      ..quadraticBezierTo(
        right - foldSize,
        top + foldSize,
        right - foldSize + cornerRadius * 0.35,
        top + foldSize,
      )
      ..lineTo(right, top + foldSize)
      ..close();

    final flapPaint = Paint()..color = const Color(0xFFE3E0D6);
    canvas.drawPath(flapPath, flapPaint);

    // Editorial Indigo vertical bookmark ribbon accent
    final ribbonLeft = left + sheetWidth * 0.16;
    final ribbonWidth = (sheetWidth * 0.13).clamp(2.5, 10.0);
    final ribbonTop = top - (s * 0.015);
    final ribbonBottom = top + (bottom - top) * 0.40;
    final notchDepth = ribbonWidth * 0.42;

    final ribbonPath = Path()
      ..moveTo(ribbonLeft, ribbonTop)
      ..lineTo(ribbonLeft + ribbonWidth, ribbonTop)
      ..lineTo(ribbonLeft + ribbonWidth, ribbonBottom)
      ..lineTo(ribbonLeft + ribbonWidth / 2, ribbonBottom - notchDepth)
      ..lineTo(ribbonLeft, ribbonBottom)
      ..close();

    final ribbonPaint = Paint()..color = accentColor;
    canvas.drawPath(ribbonPath, ribbonPaint);

    // Three minimal typographic ink-lines
    final linePaint = Paint()
      ..color = const Color(0xFF18181B).withValues(alpha: 0.72)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (s * 0.038).clamp(1.4, 4.0);

    final lineLeft = left + sheetWidth * 0.18;
    final line1Y = top + (bottom - top) * 0.54;
    final line2Y = top + (bottom - top) * 0.67;
    final line3Y = top + (bottom - top) * 0.80;

    canvas.drawLine(
      Offset(lineLeft, line1Y),
      Offset(right - sheetWidth * 0.18, line1Y),
      linePaint,
    );
    canvas.drawLine(
      Offset(lineLeft, line2Y),
      Offset(right - sheetWidth * 0.24, line2Y),
      linePaint,
    );
    canvas.drawLine(
      Offset(lineLeft, line3Y),
      Offset(right - sheetWidth * 0.38, line3Y),
      linePaint..color = accentColor.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(covariant _FoldedFolioPainter oldDelegate) {
    return oldDelegate.showContainer != showContainer ||
        oldDelegate.isDark != isDark ||
        oldDelegate.accentColor != accentColor;
  }
}
