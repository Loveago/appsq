import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/providers/app_state_providers.dart';
import '../../../../core/routing/editorial_page_route.dart';
import '../../../../core/widgets/editorial_badge.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../notes/presentation/note_editor_screen.dart';

class DailyBriefingDialog extends ConsumerWidget {
  const DailyBriefingDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final profile = ref.watch(userProfileProvider);

    final tasks = ref.watch(tasksProvider);
    final notes = ref.watch(notesProvider);
    final pendingTasks = tasks.where((t) => !t.isCompleted).take(3).toList();

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 34),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: colors.border,
          width: 0.8,
        ),
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          // Drag Handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colors.borderHighlight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Header with PRO badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: colors.success.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.wb_sunny_outlined, color: colors.success, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Daily Briefing',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const EditorialBadge(label: 'PRO', compact: true),
                        ],
                      ),
                      Text(
                        notes.isNotEmpty
                            ? '07:00 AM • Summary from ${notes.length} active ${notes.length == 1 ? 'note' : 'notes'}'
                            : '07:00 AM • Ready for your day',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(Icons.copy_rounded, size: 17, color: colors.textSecondary),
                    tooltip: 'Copy Brief',
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      final buffer = StringBuffer('Daily Briefing\n');
                      if (pendingTasks.isEmpty) {
                        buffer.writeln('No pending priorities right now.');
                      } else {
                        for (final t in pendingTasks) {
                          buffer.writeln('- [ ] ${t.title} (${t.project} • ${t.dueTime})');
                        }
                      }
                      Clipboard.setData(ClipboardData(text: buffer.toString().trim()));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Daily briefing copied to clipboard'),
                          duration: Duration(milliseconds: 1300),
                        ),
                      );
                    },
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, size: 18, color: colors.textSecondary),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Greeting Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.success.withValues(alpha: colors.isDark ? 0.12 : 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: colors.success.withValues(alpha: 0.28),
                width: 0.8,
              ),
            ),
            child: Row(
              children: [
                const Text('👋', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.fullName.isNotEmpty
                            ? 'Good morning, ${profile.fullName.split(' ')[0]}'
                            : 'Good morning!',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        pendingTasks.isNotEmpty
                            ? 'Here is what matters most today to keep your projects on schedule.'
                            : 'Your workspace is clear. Capture thoughts or tasks anytime.',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Priority Tasks Section
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(shape: BoxShape.circle, color: colors.danger),
              ),
              const SizedBox(width: 6),
              Text(
                pendingTasks.isNotEmpty
                    ? '${pendingTasks.length} CRITICAL ${pendingTasks.length == 1 ? 'PRIORITY' : 'PRIORITIES'}'
                    : 'NO CRITICAL PRIORITIES',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: colors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (pendingTasks.isNotEmpty)
            ...pendingTasks.map(
              (t) => _buildPriorityItem(
                t.title,
                '${t.project} • ${t.dueTime}',
                colors,
                onTap: () {
                  HapticFeedback.lightImpact();
                  ref.read(tasksProvider.notifier).toggleTask(t.id);
                },
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No pending priorities right now. All caught up!',
                style: TextStyle(
                  fontSize: 12,
                  color: colors.textMuted,
                ),
              ),
            ),

          const SizedBox(height: 16),

          // Contextual Insight
          Row(
            children: [
              Icon(Icons.lightbulb_outline_rounded, size: 14, color: colors.warning),
              const SizedBox(width: 6),
              Text(
                'DAILY FOCUS',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: colors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.warning.withValues(alpha: colors.isDark ? 0.12 : 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colors.warning.withValues(alpha: 0.28),
                width: 0.8,
              ),
            ),
            child: Text(
              pendingTasks.isNotEmpty
                  ? 'You have ${pendingTasks.length} pending items queued. Tackle your top priority first to maintain steady momentum.'
                  : 'Start capturing thoughts, recordings, or notes to surface helpful context for your day.',
              style: TextStyle(
                fontSize: 12,
                color: colors.textPrimary,
                height: 1.4,
              ),
            ),
          ),

          const SizedBox(height: 20),

          // CTA
          if (notes.isEmpty) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    EditorialPageRoute(builder: (_) => const NoteEditorScreen()),
                  );
                },
                icon: Icon(Icons.edit_note_rounded, size: 18, color: colors.accent),
                label: Text(
                  'Start Morning Note',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: colors.accent),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: colors.accent.withValues(alpha: 0.4)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.accent,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text(
                'Got It — Start My Day',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ),
          ),
          ],
        ),
      ),
    );
  }

  Widget _buildPriorityItem(
    String title,
    String subtitle,
    AppColorPalette colors, {
    VoidCallback? onTap,
  }) {
    return FadeSlideIn(
      child: PressableScale(
        enableHaptic: false,
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(Icons.check_circle_outline_rounded, size: 16, color: colors.success),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
