import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

enum EditorialBadgeVariant {
  tonal,
  solid,
  outlined,
}

/// Crisp matte tonal pill badge with zero neon gradients or glow shadows.
class EditorialBadge extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? color;
  final EditorialBadgeVariant variant;
  final bool compact;

  const EditorialBadge({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.variant = EditorialBadgeVariant.tonal,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final tone = color ?? palette.accent;

    final Color bgColor;
    final Color fgColor;
    final BorderSide borderSide;

    switch (variant) {
      case EditorialBadgeVariant.solid:
        bgColor = tone;
        fgColor = Colors.white;
        borderSide = BorderSide.none;
        break;
      case EditorialBadgeVariant.outlined:
        bgColor = Colors.transparent;
        fgColor = tone;
        borderSide = BorderSide(color: tone.withValues(alpha: 0.35), width: 1);
        break;
      case EditorialBadgeVariant.tonal:
        bgColor = tone.withValues(alpha: palette.isDark ? 0.16 : 0.1);
        fgColor = tone;
        borderSide = BorderSide(
          color: tone.withValues(alpha: palette.isDark ? 0.28 : 0.18),
          width: 1,
        );
        break;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 4.5,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(99),
        border: borderSide == BorderSide.none
            ? null
            : Border.fromBorderSide(borderSide),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 11 : 12.5, color: fgColor),
            SizedBox(width: compact ? 4 : 5),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.25,
              height: 1.1,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }
}
