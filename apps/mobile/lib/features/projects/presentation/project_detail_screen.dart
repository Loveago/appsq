import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/models/project_model.dart';
import '../../../../core/models/task_model.dart';
import '../../../../core/providers/app_state_providers.dart';
import '../../../../core/routing/editorial_page_route.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../notes/presentation/note_editor_screen.dart';

class ProjectDetailScreen extends ConsumerWidget {
  final String projectId;

  const ProjectDetailScreen({
    super.key,
    required this.projectId,
  });

  static Widget _heroFlightShuttleBuilder(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection flightDirection,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    final Widget toHero = toHeroContext.widget;
    return Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle.merge(
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        child: toHero,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final projects = ref.watch(projectsProvider);
    final notes = ref.watch(notesProvider);
    final tasks = ref.watch(tasksProvider);

    final project = projects.where((p) => p.id == projectId).firstOrNull ??
        (projects.isNotEmpty
            ? projects.first
            : ProjectModel(
                id: projectId,
                name: 'New Project',
                description: 'Project details and task management.',
                colorHex: '#6366F1',
                icon: 'folder',
                aiSummary: 'No active tasks yet. Capture thoughts to build this project.',
                noteCount: 0,
                taskCount: 0,
                meetingCount: 0,
              ));

    final projectNotes = notes.where((n) => n.projectId == project.id).toList();
    final projectTasks = tasks.where((t) => t.project == project.name || t.project.contains(project.name)).toList();
    final totalTasks = projectTasks.isNotEmpty ? projectTasks.length : project.taskCount;
    final completedTasks = projectTasks.where((t) => t.isCompleted).length;
    final progress = totalTasks > 0 ? (completedTasks / totalTasks).clamp(0.0, 1.0) : 0.0;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colors.border,
                width: 0.8,
              ),
            ),
            child: Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 14,
              color: colors.textPrimary,
            ),
          ),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: colors.accentMuted,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.folder_special_rounded, color: colors.accent, size: 16),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                project.name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
        physics: const BouncingScrollPhysics(),
        children: [
          // Project Headline & Description
          Hero(
            tag: 'project-title-${project.id}',
            flightShuttleBuilder: _heroFlightShuttleBuilder,
            child: Material(
              type: MaterialType.transparency,
              child: Text(
                project.name,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            project.description,
            style: TextStyle(
              fontSize: 13,
              color: colors.textSecondary,
              height: 1.4,
            ),
          ),

          const SizedBox(height: 16),

          // Overview Statistics Grid
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: colors.border,
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PROJECT OVERVIEW',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: colors.textMuted,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildMetricCol('${project.noteCount} Notes', Icons.description_rounded, colors.accent, colors),
                    _buildMetricCol('$totalTasks Tasks', Icons.check_circle_rounded, colors.success, colors),
                    _buildMetricCol('${project.meetingCount} Audio', Icons.graphic_eq_rounded, colors.accent, colors),
                    _buildMetricCol('${project.people.length} People', Icons.people_alt_rounded, colors.warning, colors),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'COMPLETION',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: colors.textMuted,
                      ),
                    ),
                    Text(
                      '$completedTasks of $totalTasks tasks done',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: colors.surfaceElevated,
                    valueColor: AlwaysStoppedAnimation<Color>(colors.success),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Scoped Quick Actions
          Row(
            children: [
              Expanded(
                child: PressableScale(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.push(
                      context,
                      EditorialPageRoute(
                        builder: (_) => const NoteEditorScreen(),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: colors.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.note_add_outlined, size: 15, color: colors.accent),
                        const SizedBox(width: 6),
                        Text(
                          'New Note in Project',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PressableScale(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _showNewProjectTaskDialog(context, ref, project.name, colors);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: colors.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_task_rounded, size: 15, color: colors.success),
                        const SizedBox(width: 6),
                        Text(
                          'New Task in Project',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Project Summary Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.accentMuted,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: colors.accent.withValues(alpha: 0.25),
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.auto_awesome_outlined, size: 15, color: colors.accent),
                    const SizedBox(width: 8),
                    Text(
                      'PROJECT SUMMARY',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  project.aiSummary,
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.textPrimary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Next Tasks Checklist
          Text(
            'NEXT ACTION ITEMS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
              color: colors.textMuted,
            ),
          ),
          const SizedBox(height: 8),

          Container(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colors.border,
                width: 0.8,
              ),
            ),
            child: Column(
              children: [
                for (int i = 0; i < project.nextTasks.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        Icon(
                          Icons.radio_button_unchecked_rounded,
                          size: 16,
                          color: colors.accent,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            project.nextTasks[i],
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (i < project.nextTasks.length - 1)
                    Divider(height: 1, color: colors.border),
                ],
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Connected Notes in Project
          Text(
            'CONNECTED PROJECT NOTES (${projectNotes.length})',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
              color: colors.textMuted,
            ),
          ),
          const SizedBox(height: 8),

          for (final note in projectNotes)
            PressableScale(
              onTap: () {
                Navigator.push(
                  context,
                  EditorialPageRoute(
                    builder: (context) => NoteEditorScreen(
                      noteId: note.id,
                      initialTitle: note.title,
                      initialContent: note.content,
                      tag: note.tag,
                      tagColor: note.tagColor,
                      initialImagePaths: note.imagePaths,
                      initialAudioPath: note.audioPath,
                    ),
                  ),
                );
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: colors.border,
                    width: 0.8,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            note.title,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            note.snippet,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios_rounded, size: 12, color: colors.textMuted),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showNewProjectTaskDialog(
    BuildContext context,
    WidgetRef ref,
    String projectName,
    AppColorPalette colors,
  ) {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text(
          'New Task in $projectName',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: colors.textPrimary),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: TextStyle(color: colors.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'What needs to be done?',
            hintStyle: TextStyle(color: colors.textMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text('Cancel', style: TextStyle(color: colors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: colors.accent),
            onPressed: () {
              final title = controller.text.trim();
              if (title.isEmpty) return;
              HapticFeedback.lightImpact();
              ref.read(tasksProvider.notifier).addTask(
                    TaskModel(
                      id: DateTime.now().millisecondsSinceEpoch.toString(),
                      title: title,
                      project: projectName,
                      priority: 'medium',
                      dueTime: 'Today',
                      isAiExtracted: false,
                      isCompleted: false,
                    ),
                  );
              Navigator.pop(dialogCtx);
            },
            child: const Text('Add Task', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCol(String label, IconData icon, Color color, AppColorPalette colors) {
    return Column(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
      ],
    );
  }
}
