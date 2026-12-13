import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/models/reminder_model.dart';
import '../../../../core/providers/app_state_providers.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/routing/editorial_page_route.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/skeleton_loader.dart';
import '../../notes/presentation/note_editor_screen.dart';

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final reminders = ref.watch(remindersProvider);

    final upcoming = reminders.where((r) => !r.isCompleted && !r.isCancelled && !r.isOverdue).toList();
    final overdue = reminders.where((r) => r.isOverdue).toList();
    final completed = reminders.where((r) => r.isCompleted).toList();

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        elevation: 0,
        title: Text(
          'Reminders & Follow-ups',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: colors.textSecondary, size: 20),
            tooltip: 'Refresh',
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(remindersProvider.notifier).loadReminders();
            },
          ),
          const SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: colors.accent,
          indicatorWeight: 2,
          labelColor: colors.accent,
          unselectedLabelColor: colors.textSecondary,
          labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.normal),
          onTap: (_) => HapticFeedback.selectionClick(),
          tabs: [
            Tab(text: 'Upcoming (${upcoming.length})'),
            Tab(text: 'Overdue (${overdue.length})'),
            Tab(text: 'Done (${completed.length})'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: colors.accent,
        icon: const Icon(Icons.add_alarm_rounded, color: Colors.white, size: 20),
        label: const Text(
          'New Reminder',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
        ),
        onPressed: () {
          HapticFeedback.selectionClick();
          _showCreateReminderDialog(context);
        },
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildReminderList(upcoming, 'No upcoming reminders. Set a reminder for notes, tasks, or follow-ups.', colors),
          _buildReminderList(overdue, 'No overdue reminders! You are completely on track.', colors, isOverdueTab: true),
          _buildReminderList(completed, 'No completed reminders yet.', colors),
        ],
      ),
    );
  }

  Future<void> _moveAllOverdueToToday(List<ReminderModel> overdue) async {
    HapticFeedback.lightImpact();
    final now = DateTime.now();
    final target = DateTime(now.year, now.month, now.day, 18, 0).isAfter(now)
        ? DateTime(now.year, now.month, now.day, 18, 0)
        : now.add(const Duration(hours: 1));

    for (final item in overdue) {
      await ref.read(remindersProvider.notifier).snoozeReminder(item.id, customUntil: target);
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Moved ${overdue.length} overdue reminder(s) to Today')),
      );
    }
  }

  Widget _buildReminderList(
    List<ReminderModel> items,
    String emptyMessage,
    AppColorPalette colors, {
    bool isOverdueTab = false,
  }) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: colors.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.border),
                ),
                child: Icon(Icons.access_time_rounded, color: colors.textMuted, size: 28),
              ),
              const SizedBox(height: 16),
              Text(
                emptyMessage,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: colors.accent,
      backgroundColor: colors.surfaceElevated,
      onRefresh: () => ref.read(remindersProvider.notifier).loadReminders(),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
        itemCount: items.length + (isOverdueTab ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (isOverdueTab && index == 0) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: colors.warning.withValues(alpha: colors.isDark ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.warning.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.schedule_rounded, size: 16, color: colors.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${items.length} overdue ${items.length == 1 ? 'item' : 'items'}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _moveAllOverdueToToday(items),
                    style: TextButton.styleFrom(
                      foregroundColor: colors.accent,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    ),
                    child: const Text(
                      'Move all to Today',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            );
          }
          final item = items[isOverdueTab ? index - 1 : index];
          return _buildReminderCard(item, colors);
        },
      ),
    );
  }

  Widget _buildReminderCard(ReminderModel item, AppColorPalette colors) {
    final effectiveTime = item.snoozedUntil ?? item.remindAt;
    final isOverdue = item.isOverdue;

    return FadeSlideIn(
      child: Dismissible(
        key: Key(item.id),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(
            color: colors.danger.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(Icons.delete_outline_rounded, color: colors.danger, size: 24),
        ),
        onDismissed: (_) {
          HapticFeedback.mediumImpact();
          ref.read(remindersProvider.notifier).deleteReminder(item.id);
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isOverdue ? colors.danger.withValues(alpha: 0.4) : colors.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Completion checkbox
                  PressableScale(
                    enableHaptic: false,
                    onTap: () {
                      if (!item.isCompleted) {
                        HapticFeedback.lightImpact();
                        ref.read(remindersProvider.notifier).completeReminder(item.id);
                      }
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 22,
                      height: 22,
                      margin: const EdgeInsets.only(top: 2, right: 10),
                      decoration: BoxDecoration(
                        color: item.isCompleted ? colors.success : Colors.transparent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: item.isCompleted ? colors.success : colors.textMuted,
                          width: 1.8,
                        ),
                      ),
                      child: item.isCompleted
                          ? const Icon(Icons.check, size: 14, color: Colors.white)
                          : null,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: TextStyle(
                            color: item.isCompleted ? colors.textMuted : colors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            decoration: item.isCompleted ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        if (item.description != null && item.description!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            item.description!,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!item.isCompleted)
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_vert_rounded, color: colors.textMuted, size: 18),
                      color: colors.surfaceElevated,
                      onSelected: (action) {
                        if (action == 'snooze_15') {
                          ref.read(remindersProvider.notifier).snoozeReminder(item.id, minutes: 15);
                        } else if (action == 'snooze_60') {
                          ref.read(remindersProvider.notifier).snoozeReminder(item.id, minutes: 60);
                        } else if (action == 'snooze_tomorrow') {
                          ref.read(remindersProvider.notifier).snoozeReminder(item.id, minutes: 1440);
                        } else if (action == 'delete') {
                          ref.read(remindersProvider.notifier).deleteReminder(item.id);
                        }
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: 'snooze_15',
                          child: Text('Snooze 15 minutes', style: TextStyle(color: colors.textPrimary, fontSize: 13)),
                        ),
                        PopupMenuItem(
                          value: 'snooze_60',
                          child: Text('Snooze 1 hour', style: TextStyle(color: colors.textPrimary, fontSize: 13)),
                        ),
                        PopupMenuItem(
                          value: 'snooze_tomorrow',
                          child: Text('Snooze to tomorrow', style: TextStyle(color: colors.textPrimary, fontSize: 13)),
                        ),
                        const PopupMenuDivider(),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete reminder', style: TextStyle(color: colors.danger, fontSize: 13)),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  // Scheduled time chip
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isOverdue ? colors.danger.withValues(alpha: 0.12) : colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isOverdue ? colors.danger.withValues(alpha: 0.3) : colors.border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 12,
                          color: isOverdue ? colors.danger : colors.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          DateFormat('MMM d, h:mm a').format(effectiveTime),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: isOverdue ? colors.danger : colors.textPrimary,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (item.recurrenceRule != 'NONE') ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(
                        color: colors.accentMuted,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.accent.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        item.recurrenceRule,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: colors.accent,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  // Linked note chip if present
                  if (item.noteId != null && item.noteId!.isNotEmpty)
                    PressableScale(
                      onTap: () {
                        final notes = ref.read(notesProvider);
                        final matches = notes.where((n) => n.id == item.noteId).toList();
                        if (matches.isNotEmpty) {
                          Navigator.of(context).push(
                            EditorialPageRoute(
                              builder: (_) => NoteEditorScreen.fromNote(matches.first),
                            ),
                          );
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: colors.accentMuted,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: colors.accent.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.notes_rounded, size: 12, color: colors.accent),
                            const SizedBox(width: 4),
                            Text(
                              'Linked Note',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: colors.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCreateReminderDialog(BuildContext context, {String? defaultNoteId, String? defaultTitle}) {
    final titleController = TextEditingController(text: defaultTitle ?? '');
    final descriptionController = TextEditingController();
    final aiInputController = TextEditingController();
    DateTime selectedDateTime = DateTime.now().add(const Duration(hours: 1));
    String recurrence = 'NONE';
    bool isAiParsing = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final colors = AppColors.of(modalCtx);
          return Container(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(top: BorderSide(color: colors.border)),
            ),
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Set a Reminder',
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded, color: colors.textSecondary, size: 20),
                        onPressed: () => Navigator.of(modalCtx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Natural Language input bar
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: colors.accent.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.auto_awesome_outlined, color: colors.accent, size: 14),
                            const SizedBox(width: 6),
                            Text(
                              'Quick Schedule',
                              style: TextStyle(
                                color: colors.accent,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: aiInputController,
                                style: TextStyle(color: colors.textPrimary, fontSize: 12),
                                decoration: InputDecoration(
                                  isDense: true,
                                  hintText: 'e.g., "Remind me to call John tomorrow at 3pm"',
                                  hintStyle: TextStyle(color: colors.textMuted, fontSize: 12),
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                            if (isAiParsing)
                              const SkeletonBox(width: 28, height: 14, borderRadius: 4)
                            else
                              IconButton(
                                icon: Icon(Icons.arrow_forward_rounded, color: colors.accent, size: 18),
                                onPressed: () async {
                                  final text = aiInputController.text.trim();
                                  if (text.isEmpty) return;
                                  setModalState(() => isAiParsing = true);
                                  final result = await ApiClient.instance.aiParseReminder(text);
                                  setModalState(() => isAiParsing = false);
                                  if (result != null) {
                                    if (result['title'] != null) {
                                      titleController.text = result['title'].toString();
                                    }
                                    if (result['remindAt'] != null) {
                                      final parsed = DateTime.tryParse(result['remindAt'].toString());
                                      if (parsed != null) {
                                        setModalState(() => selectedDateTime = parsed);
                                      }
                                    }
                                    if (result['recurrenceRule'] != null) {
                                      setModalState(() => recurrence = result['recurrenceRule'].toString());
                                    }
                                  }
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Title field
                  TextField(
                    controller: titleController,
                    style: TextStyle(color: colors.textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      labelText: 'Reminder Title',
                      labelStyle: TextStyle(color: colors.textSecondary, fontSize: 13),
                      filled: true,
                      fillColor: colors.surfaceElevated,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: colors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: colors.border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Description field
                  TextField(
                    controller: descriptionController,
                    style: TextStyle(color: colors.textPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'Notes or details (optional)',
                      labelStyle: TextStyle(color: colors.textSecondary, fontSize: 13),
                      filled: true,
                      fillColor: colors.surfaceElevated,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: colors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: colors.border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Quick-tap time chips
                  SizedBox(
                    height: 32,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final chip in [
                          (
                            'In 30m',
                            DateTime.now().add(const Duration(minutes: 30)),
                          ),
                          (
                            'Tonight 6 PM',
                            () {
                              final n = DateTime.now();
                              final t = DateTime(n.year, n.month, n.day, 18, 0);
                              return t.isAfter(n) ? t : t.add(const Duration(days: 1));
                            }(),
                          ),
                          (
                            'Tomorrow 9 AM',
                            () {
                              final t = DateTime.now().add(const Duration(days: 1));
                              return DateTime(t.year, t.month, t.day, 9, 0);
                            }(),
                          ),
                          (
                            'Next Monday',
                            () {
                              final n = DateTime.now();
                              final daysUntilMon = (DateTime.monday - n.weekday + 7) % 7;
                              final addDays = daysUntilMon == 0 ? 7 : daysUntilMon;
                              final m = n.add(Duration(days: addDays));
                              return DateTime(m.year, m.month, m.day, 9, 0);
                            }(),
                          ),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ActionChip(
                              label: Text(
                                chip.$1,
                                style: TextStyle(fontSize: 11.5, color: colors.textPrimary),
                              ),
                              backgroundColor: colors.surfaceElevated,
                              side: BorderSide(color: colors.border),
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                setModalState(() => selectedDateTime = chip.$2);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Date and time picker
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: colors.border),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: Icon(Icons.calendar_today_rounded, size: 16, color: colors.accent),
                          label: Text(
                            DateFormat('MMM d, y').format(selectedDateTime),
                            style: TextStyle(color: colors.textPrimary, fontSize: 12),
                          ),
                          onPressed: () async {
                            final date = await showDatePicker(
                              context: modalCtx,
                              initialDate: selectedDateTime,
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(const Duration(days: 365)),
                            );
                            if (date != null) {
                              setModalState(() {
                                selectedDateTime = DateTime(
                                  date.year,
                                  date.month,
                                  date.day,
                                  selectedDateTime.hour,
                                  selectedDateTime.minute,
                                );
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: colors.border),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: Icon(Icons.access_time_rounded, size: 16, color: colors.accent),
                          label: Text(
                            DateFormat('h:mm a').format(selectedDateTime),
                            style: TextStyle(color: colors.textPrimary, fontSize: 12),
                          ),
                          onPressed: () async {
                            final time = await showTimePicker(
                              context: modalCtx,
                              initialTime: TimeOfDay.fromDateTime(selectedDateTime),
                            );
                            if (time != null) {
                              setModalState(() {
                                selectedDateTime = DateTime(
                                  selectedDateTime.year,
                                  selectedDateTime.month,
                                  selectedDateTime.day,
                                  time.hour,
                                  time.minute,
                                );
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Recurrence selector
                  Row(
                    children: [
                      Text(
                        'Repeat:',
                        style: TextStyle(color: colors.textSecondary, fontSize: 13),
                      ),
                      const SizedBox(width: 12),
                      DropdownButton<String>(
                        value: recurrence,
                        dropdownColor: colors.surfaceElevated,
                        underline: const SizedBox(),
                        style: TextStyle(color: colors.accent, fontSize: 13, fontWeight: FontWeight.bold),
                        items: const [
                          DropdownMenuItem(value: 'NONE', child: Text('Does not repeat')),
                          DropdownMenuItem(value: 'DAILY', child: Text('Daily')),
                          DropdownMenuItem(value: 'WEEKLY', child: Text('Weekly')),
                          DropdownMenuItem(value: 'MONTHLY', child: Text('Monthly')),
                        ],
                        onChanged: (val) {
                          if (val != null) setModalState(() => recurrence = val);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Create button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.accent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () async {
                        final title = titleController.text.trim();
                        if (title.isEmpty) return;

                        HapticFeedback.lightImpact();
                        await ref.read(remindersProvider.notifier).addReminder(
                              title: title,
                              description: descriptionController.text.trim().isNotEmpty
                                  ? descriptionController.text.trim()
                                  : null,
                              remindAt: selectedDateTime,
                              noteId: defaultNoteId,
                              recurrenceRule: recurrence,
                            );

                        if (context.mounted) {
                          Navigator.of(modalCtx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Reminder set successfully')),
                          );
                        }
                      },
                      child: const Text(
                        'Save Reminder',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
