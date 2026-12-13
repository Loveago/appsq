import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/editorial_badge.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/models/task_model.dart';
import '../../../../core/providers/app_state_providers.dart';
import 'widgets/smart_lists_view.dart';

class TasksScreen extends StatelessWidget {
  final VoidCallback? onBack;
  final Function(String sourceId)? onOpenSource;
  final int initialTab;

  const TasksScreen({
    super.key,
    this.onBack,
    this.onOpenSource,
    this.initialTab = 0,
  });

  @override
  Widget build(BuildContext context) {
    try {
      ProviderScope.containerOf(context, listen: false);
      return _TasksScreenView(
        onBack: onBack,
        onOpenSource: onOpenSource,
        initialTab: initialTab,
      );
    } catch (_) {
      return ProviderScope(
        child: _TasksScreenView(
          onBack: onBack,
          onOpenSource: onOpenSource,
          initialTab: initialTab,
        ),
      );
    }
  }
}

class _TasksScreenView extends ConsumerStatefulWidget {
  final VoidCallback? onBack;
  final Function(String sourceId)? onOpenSource;
  final int initialTab;

  const _TasksScreenView({
    this.onBack,
    this.onOpenSource,
    this.initialTab = 0,
  });

  @override
  ConsumerState<_TasksScreenView> createState() => _TasksScreenViewState();
}

class _TasksScreenViewState extends ConsumerState<_TasksScreenView> {
  late int _mainTab; // 0: Tasks, 1: Smart Lists
  int _selectedFilterIndex = 0; // 0: All, 1: Urgent, 2: From Notes, 3: Completed
  bool _showSearch = false;
  String _searchQuery = '';
  String _newTaskPriority = 'medium';
  String _newTaskDue = 'Today';
  final TextEditingController _newTaskController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _mainTab = widget.initialTab;
  }

  @override
  void dispose() {
    _newTaskController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<TaskModel> _filterTasks(List<TaskModel> tasks) {
    Iterable<TaskModel> result;
    switch (_selectedFilterIndex) {
      case 1:
        result = tasks.where((t) => t.priority == 'high' && !t.isCompleted);
        break;
      case 2:
        result = tasks.where((t) => t.isAiExtracted && !t.isCompleted);
        break;
      case 3:
        result = tasks.where((t) => t.isCompleted);
        break;
      default:
        result = tasks;
    }

    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      result = result.where(
        (t) =>
            t.title.toLowerCase().contains(q) ||
            t.project.toLowerCase().contains(q) ||
            (t.description?.toLowerCase().contains(q) ?? false),
      );
    }
    return result.toList();
  }

  void _addNewTask(String text) {
    if (text.trim().isEmpty) return;
    HapticFeedback.lightImpact();
    final newTask = TaskModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: text.trim(),
      project: 'Quick Capture',
      priority: _newTaskPriority,
      dueTime: _newTaskDue,
      isAiExtracted: false,
      isCompleted: false,
    );
    ref.read(tasksProvider.notifier).addTask(newTask);
    _newTaskController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final allTasks = ref.watch(tasksProvider);
    final filteredTasks = _filterTasks(allTasks);
    final activeCount = allTasks.where((t) => !t.isCompleted).length;
    final urgentCount =
        allTasks.where((t) => t.priority == 'high' && !t.isCompleted).length;
    final aiCount =
        allTasks.where((t) => t.isAiExtracted && !t.isCompleted).length;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: widget.onBack != null
            ? IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colors.borderHighlight,
                      width: 0.8,
                    ),
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 14,
                    color: colors.textPrimary,
                  ),
                ),
                onPressed: widget.onBack,
              )
            : null,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: colors.borderHighlight),
              ),
              child: Icon(
                Icons.check_circle_outline_rounded,
                color: colors.success,
                size: 15,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Action Items',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  '$activeCount active tasks • Synced',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (_mainTab == 0)
            IconButton(
              onPressed: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _showSearch = !_showSearch;
                  if (!_showSearch) {
                    _searchQuery = '';
                    _searchController.clear();
                  }
                });
              },
              icon: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: _showSearch ? colors.accentMuted : colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: _showSearch ? colors.accent : colors.border,
                  ),
                ),
                child: Icon(
                  _showSearch ? Icons.close_rounded : Icons.search_rounded,
                  color: _showSearch ? colors.accent : colors.textSecondary,
                  size: 15,
                ),
              ),
              tooltip: _showSearch ? 'Close Search' : 'Search Tasks',
            ),
          IconButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Reviewed your notes and extracted 1 new task.',
                  ),
                  duration: Duration(milliseconds: 1400),
                ),
              );
            },
            icon: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: colors.border),
              ),
              child: Icon(
                Icons.auto_awesome_outlined,
                color: colors.textSecondary,
                size: 15,
              ),
            ),
            tooltip: 'Sync Tasks from Notes',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Segmented Switch: Action Items vs Smart Lists
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _mainTab = 0);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 7.5),
                        decoration: BoxDecoration(
                          color: _mainTab == 0
                              ? colors.surfaceElevated
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: _mainTab == 0
                              ? Border.all(color: colors.borderHighlight)
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'My Tasks',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                _mainTab == 0 ? FontWeight.w600 : FontWeight.w500,
                            color: _mainTab == 0
                                ? colors.textPrimary
                                : colors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _mainTab = 1);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 7.5),
                        decoration: BoxDecoration(
                          color: _mainTab == 1
                              ? colors.surfaceElevated
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: _mainTab == 1
                              ? Border.all(color: colors.borderHighlight)
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Smart Lists',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                _mainTab == 1 ? FontWeight.w600 : FontWeight.w500,
                            color: _mainTab == 1
                                ? colors.textPrimary
                                : colors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_mainTab == 1)
            const Expanded(child: SmartListsView())
          else ...[
            // Filter Chips
            Container(
              height: 38,
              margin: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: ListView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                children: [
                  _buildFilterChip(0, 'All (${allTasks.length})', colors),
                  _buildFilterChip(1, 'Urgent ($urgentCount)', colors),
                  _buildFilterChip(2, 'From Notes ($aiCount)', colors),
                  _buildFilterChip(3, 'Completed', colors),
                ],
              ),
            ),

            // Optional Search Bar
            if (_showSearch)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: colors.accent.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, size: 16, color: colors.textMuted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          autofocus: true,
                          style: TextStyle(fontSize: 13, color: colors.textPrimary),
                          decoration: InputDecoration(
                            hintText: 'Search tasks or projects...',
                            hintStyle: TextStyle(fontSize: 12.5, color: colors.textMuted),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          onChanged: (val) => setState(() => _searchQuery = val),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Quick Add Input Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.border, width: 1),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.add_task_rounded,
                      color: colors.textMuted,
                      size: 17,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _newTaskController,
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Add an action or type raw thought...',
                          hintStyle: TextStyle(
                            fontSize: 13,
                            color: colors.textMuted,
                          ),
                          border: InputBorder.none,
                        ),
                        onSubmitted: _addNewTask,
                      ),
                    ),
                    PressableScale(
                      onTap: () => _addNewTask(_newTaskController.text),
                      child: Container(
                        padding: const EdgeInsets.all(6.5),
                        decoration: BoxDecoration(
                          color: colors.textPrimary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.arrow_upward_rounded,
                          size: 13.5,
                          color: colors.background,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Inline Priority & Due Date Chips for Quick Add
            SizedBox(
              height: 30,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (final p in const [('low', 'Low'), ('medium', 'Medium'), ('high', 'High')])
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _newTaskPriority = p.$1);
                      },
                      child: Container(
                        margin: const EdgeInsets.only(right: 6, top: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: _newTaskPriority == p.$1 ? colors.accentMuted : colors.surface,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: _newTaskPriority == p.$1 ? colors.accent : colors.border,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          p.$2,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: _newTaskPriority == p.$1 ? FontWeight.w700 : FontWeight.w500,
                            color: _newTaskPriority == p.$1 ? colors.accent : colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 6),
                  for (final d in const ['Today', 'Tomorrow', 'This Week'])
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _newTaskDue = d);
                      },
                      child: Container(
                        margin: const EdgeInsets.only(right: 6, top: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: _newTaskDue == d ? colors.surfaceElevated : colors.surface,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: _newTaskDue == d ? colors.textPrimary : colors.border,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          d,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: _newTaskDue == d ? FontWeight.w700 : FontWeight.w500,
                            color: _newTaskDue == d ? colors.textPrimary : colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // Task List
            Expanded(
              child: filteredTasks.isEmpty
                  ? Center(
                      child: Text(
                        'No tasks in this category',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: colors.textMuted,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                      physics: const BouncingScrollPhysics(),
                      itemCount: filteredTasks.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final task = filteredTasks[index];
                        return _buildTaskCard(task, colors, index);
                      },
                    ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFilterChip(int index, String label, AppColorPalette colors) {
    final isSelected = _selectedFilterIndex == index;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedFilterIndex = index);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? colors.textPrimary : colors.surface,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSelected ? colors.textPrimary : colors.border,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? colors.background : colors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildTaskCard(TaskModel task, AppColorPalette colors, int index) {
    final Color priorityColor;
    if (task.priority == 'high') {
      priorityColor = colors.danger;
    } else if (task.priority == 'medium') {
      priorityColor = colors.warning;
    } else {
      priorityColor = colors.success;
    }

    return FadeSlideIn(
      child: Dismissible(
        key: ValueKey('task_${task.id}'),
        background: Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: 20),
          decoration: BoxDecoration(
            color: colors.success.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(Icons.check_rounded, color: colors.success, size: 22),
        ),
        secondaryBackground: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(
            color: colors.danger.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(Icons.delete_outline_rounded, color: colors.danger, size: 22),
        ),
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            HapticFeedback.lightImpact();
            ref.read(tasksProvider.notifier).toggleTask(task.id);
            return false;
          }
          return true;
        },
        onDismissed: (_) {
          HapticFeedback.mediumImpact();
          ref.read(tasksProvider.notifier).deleteTask(task.id);
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Deleted "${task.title}"'),
              duration: const Duration(seconds: 5),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () {
                  ref.read(tasksProvider.notifier).addTask(task);
                },
              ),
            ),
          );
        },
        child: PressableScale(
          enableHaptic: false,
          onTap: () {
            HapticFeedback.lightImpact();
            ref.read(tasksProvider.notifier).toggleTask(task.id);
          },
          child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border, width: 1),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Things 3 / Linear style tactile checkbox indicator
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: task.isCompleted
                        ? colors.success
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: task.isCompleted
                          ? colors.success
                          : colors.textMuted,
                      width: 1.4,
                    ),
                  ),
                  child: task.isCompleted
                      ? const Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white,
                        )
                      : null,
                ),
              ),

              const SizedBox(width: 14),

              // Task Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // Priority Dot
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: priorityColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Project Tag
                        Text(
                          task.project.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: colors.textMuted,
                          ),
                        ),
                        if (task.stepNumber != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surfaceElevated,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'STEP ${task.stepNumber}',
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                        if (task.isAiExtracted) ...[
                          const SizedBox(width: 8),
                          const EditorialBadge(
                            label: 'From Note',
                            icon: Icons.auto_awesome_outlined,
                            compact: true,
                          ),
                        ],
                        const Spacer(),
                        Text(
                          task.dueTime,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    // Title
                    Text(
                      task.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                        color: task.isCompleted
                            ? colors.textMuted
                            : colors.textPrimary,
                      ),
                    ),

                    if (task.description != null &&
                        task.description!.trim().isNotEmpty &&
                        task.description!.trim() != task.title.trim()) ...[
                      const SizedBox(height: 4),
                      Text(
                        task.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w400,
                          color: colors.textMuted,
                        ),
                      ),
                    ],

                    if (task.sourceNote != null) ...[
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () => widget.onOpenSource?.call(task.id),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: colors.border,
                              width: 0.6,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.link_rounded,
                                size: 11,
                                color: colors.accent,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                task.sourceNote!,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: colors.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
