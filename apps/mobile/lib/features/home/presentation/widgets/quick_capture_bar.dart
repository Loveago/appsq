import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/fade_slide_in.dart';

class QuickCaptureBar extends StatelessWidget {
  final Function(String mode)? onCaptureSelected;

  const QuickCaptureBar({super.key, this.onCaptureSelected});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isDark = colors.isDark;

    final items = [
      (
        id: 'write',
        icon: Icons.edit_note_rounded,
        label: 'Write',
        accent: isDark ? AppColors.pillWriteTextDark : AppColors.pillWriteTextLight,
      ),
      (
        id: 'today',
        icon: Icons.today_rounded,
        label: "Today's Note",
        accent: isDark ? AppColors.pillWriteTextDark : AppColors.pillWriteTextLight,
      ),
      (
        id: 'templates',
        icon: Icons.dashboard_customize_outlined,
        label: 'Templates',
        accent: isDark ? AppColors.pillVoiceTextDark : AppColors.pillVoiceTextLight,
      ),
      (
        id: 'voice',
        icon: Icons.mic_rounded,
        label: 'Voice',
        accent: isDark ? AppColors.pillVoiceTextDark : AppColors.pillVoiceTextLight,
      ),
      (
        id: 'scan',
        icon: Icons.document_scanner_rounded,
        label: 'Scan',
        accent: isDark ? AppColors.pillScanTextDark : AppColors.pillScanTextLight,
      ),
      (
        id: 'photo',
        icon: Icons.camera_alt_rounded,
        label: 'Photo',
        accent: isDark ? AppColors.pillPhotoTextDark : AppColors.pillPhotoTextLight,
      ),
      (
        id: 'list',
        icon: Icons.checklist_rounded,
        label: 'List',
        accent: isDark ? AppColors.pillListTextDark : AppColors.pillListTextLight,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Text(
            'QUICK CAPTURE',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.0,
              color: colors.textMuted,
            ),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            physics: const BouncingScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (context, index) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final item = items[index];
              return FadeSlideIn(
                offset: const Offset(0.03, 0),
                child: _buildPill(
                  context,
                  icon: item.icon,
                  title: item.label,
                  accent: item.accent,
                  colors: colors,
                  isHighlighted: item.id == 'voice',
                  onTap: () => onCaptureSelected?.call(item.id),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPill(
    BuildContext context, {
    required IconData icon,
    required String title,
    required Color accent,
    required AppColorPalette colors,
    required bool isHighlighted,
    required VoidCallback onTap,
  }) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: isHighlighted ? colors.surfaceElevated : colors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isHighlighted ? colors.borderHighlight : colors.border,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: accent,
              size: 15,
            ),
            const SizedBox(width: 7),
            Text(
              title,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.15,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
