import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/routing/editorial_page_route.dart';
import '../../../../core/widgets/editorial_badge.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/skeleton_loader.dart';
import '../../../../core/providers/app_state_providers.dart';
import 'widgets/quick_capture_bar.dart';
import 'widgets/today_metric_cards.dart';
import 'widgets/daily_briefing_card.dart';
import 'widgets/continue_project_card.dart';
import 'widgets/recent_notes_list.dart';
import '../../tasks/presentation/tasks_screen.dart';
import '../../notes/presentation/notes_screen.dart';
import '../../notes/presentation/note_editor_screen.dart';
import '../../notes/presentation/ai_extract_sheet.dart';
import '../../ai_assistant/presentation/ask_notes_screen.dart';
import '../../meeting/presentation/meeting_mode_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../settings/presentation/account_profile_screen.dart';
import '../../projects/presentation/project_detail_screen.dart';
import '../../graph/presentation/knowledge_graph_screen.dart';
import '../../briefing/presentation/daily_briefing_dialog.dart';
import '../../voice/presentation/voice_capture_sheet.dart';
import '../../notifications/presentation/notifications_screen.dart';
import '../../reminders/presentation/reminders_screen.dart';
import 'package:image_picker/image_picker.dart';
import '../../ads/presentation/ad_banner_widget.dart';
import '../../../../core/services/ocr_service.dart';
import '../../../../core/services/cloud_sync_service.dart';
import '../../../../core/network/api_client.dart';
import '../../notes/presentation/note_templates.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final VoidCallback? onOpenSearch;
  final VoidCallback? onOpenMeetingMode;
  final VoidCallback? onOpenPaywall;
  final Function(int index)? onNavTap;

  const HomeScreen({
    super.key,
    this.onOpenSearch,
    this.onOpenMeetingMode,
    this.onOpenPaywall,
    this.onNavTap,
  });

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _currentNavIndex = 0;

  @override
  void initState() {
    super.initState();
    _syncEntitlements();
  }

  void _syncEntitlements() {
    ApiClient.instance.getEntitlements().then((ent) {
      if (mounted && ent.isNotEmpty) {
        ref.read(userProfileProvider.notifier).syncFromEntitlements(ent);
      }
    }).catchError((_) {});
  }

  void _onSelectTab(int index) {
    if (_currentNavIndex != index) {
      HapticFeedback.selectionClick();
    }
    setState(() => _currentNavIndex = index);
    widget.onNavTap?.call(index);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isDark = colors.isDark;

    return Scaffold(
      backgroundColor: colors.background,
      body: AmbientBackgroundGlow(
        child: Stack(
          children: [
            // Active Tab Content with smooth crossfade + slide transition
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: KeyedSubtree(
                key: ValueKey<int>(_currentNavIndex),
                child: _buildActiveTab(context, isDark),
              ),
            ),

            // Subtle bottom fade scrim so scrolling content melts under the dock
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 80,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        colors.background.withValues(alpha: 0.0),
                        colors.background.withValues(alpha: 0.78),
                        colors.background,
                      ],
                      stops: const [0.0, 0.55, 1.0],
                    ),
                  ),
                ),
              ),
            ),

            // Floating Island Capsule Nav Bar
            Positioned(
              left: 0,
              right: 0,
              bottom: 14,
              child: SafeArea(
                top: false,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: _buildBottomNav(context, isDark),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveTab(BuildContext context, bool isDark) {
    switch (_currentNavIndex) {
      case 1:
        return NotesScreen(onBack: () => _onSelectTab(0));
      case 2:
        return TasksScreen(
          onBack: () => _onSelectTab(0),
          onOpenSource: (id) => _onSelectTab(1),
        );
      case 3:
        return AskNotesScreen(
          onBack: () => _onSelectTab(0),
          bottomPadding: 88,
        );
      case 4:
        return SettingsScreen(onBack: () => _onSelectTab(0));
      default:
        return _buildHomeDashboard(context, isDark);
    }
  }

  Widget _buildHomeDashboard(BuildContext context, bool isDark) {
    final colors = AppColors.of(context);
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // Executive Spatial App Bar
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // User Avatar & App Brand
                  Expanded(
                    child: Row(
                      children: [
                        PressableScale(
                          onTap: () => _onSelectTab(4),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colors.surfaceElevated,
                              border: Border.all(
                                color: colors.borderHighlight,
                                width: 1,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Consumer(
                              builder: (context, ref, _) {
                                final p = ref.watch(userProfileProvider);
                                final initial = p.fullName.isNotEmpty
                                    ? p.fullName[0].toUpperCase()
                                    : (p.email.isNotEmpty
                                        ? p.email[0].toUpperCase()
                                        : 'V');
                                return Text(
                                  initial,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'VYNOTES',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.1,
                                  color: colors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Consumer(
                                builder: (context, ref, _) {
                                  final sync = ref.watch(cloudSyncProvider);
                                  final isOffline = sync.errorMessage != null;
                                  final statusLabel = sync.isSyncing
                                      ? 'Syncing...'
                                      : isOffline
                                          ? 'Offline mode'
                                          : sync.cloudSyncEnabled
                                              ? 'Local-first • Synced'
                                              : 'Local-first • Saved';
                                  final dotColor = sync.isSyncing
                                      ? colors.accent
                                      : isOffline
                                          ? colors.warning
                                          : colors.success;
                                  return Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          color: dotColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          statusLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: colors.textMuted,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Action Controls
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.all(3),
                        constraints: const BoxConstraints(),
                        onPressed: () {
                          Navigator.of(context).push(
                            EditorialPageRoute(
                              builder: (_) => const RemindersScreen(),
                            ),
                          );
                        },
                        icon: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: colors.border,
                              width: 0.8,
                            ),
                          ),
                          child: Icon(
                            Icons.alarm_rounded,
                            size: 14.5,
                            color: colors.textSecondary,
                          ),
                        ),
                        tooltip: 'Reminders & Follow-ups',
                      ),
                      Consumer(
                        builder: (context, ref, _) {
                          final unreadCount =
                              ref.watch(unreadNotificationCountProvider);
                          return IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.all(3),
                            constraints: const BoxConstraints(),
                            onPressed: () {
                              Navigator.of(context).push(
                                EditorialPageRoute(
                                  builder: (_) => const NotificationsScreen(),
                                ),
                              );
                            },
                            icon: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: colors.surface,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: colors.border,
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.notifications_outlined,
                                    size: 14.5,
                                    color: colors.textSecondary,
                                  ),
                                ),
                                if (unreadCount > 0)
                                  Positioned(
                                    top: -3,
                                    right: -3,
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color: colors.danger,
                                        shape: BoxShape.circle,
                                      ),
                                      constraints: const BoxConstraints(
                                        minWidth: 14,
                                        minHeight: 14,
                                      ),
                                      child: Text(
                                        unreadCount > 9 ? '9+' : '$unreadCount',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 8,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            tooltip: 'Notification Center',
                          );
                        },
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.all(3),
                        constraints: const BoxConstraints(),
                        onPressed: widget.onOpenMeetingMode ??
                            () => _openMeetingMode(context),
                        icon: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: colors.border,
                              width: 0.8,
                            ),
                          ),
                          child: Icon(
                            Icons.graphic_eq_rounded,
                            size: 14.5,
                            color: colors.isDark
                                ? AppColors.sky
                                : colors.textSecondary,
                          ),
                        ),
                        tooltip: 'Meeting Live Capture',
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.all(3),
                        constraints: const BoxConstraints(),
                        onPressed: widget.onOpenPaywall,
                        icon: EditorialBadge(
                          label: 'PRO',
                          icon: Icons.star_rounded,
                          color: colors.accent,
                          variant: EditorialBadgeVariant.solid,
                          compact: true,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Command Omnibar Search & Today's Focus Hero Card
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tactile Editorial Command Search Bar
                  PressableScale(
                    onTap: widget.onOpenSearch ?? () => _onSelectTab(3),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: colors.border,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            color: colors.textMuted,
                            size: 16,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Search notes, decisions, audio...',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.textMuted,
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surfaceElevated,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: colors.border,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.keyboard_command_key_rounded,
                                  size: 10,
                                  color: colors.textMuted,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  'K',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w600,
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

                  const SizedBox(height: 12),

                  // Editorial Focus Hero Card
                  Consumer(
                    builder: (context, ref, _) {
                      final tasks = ref.watch(tasksProvider);
                      final pendingTasks =
                          tasks.where((t) => !t.isCompleted).toList();
                      final notes = ref.watch(notesProvider);

                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: colors.border,
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SubtlePulse(
                                        child: Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: colors.success,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          pendingTasks.isNotEmpty
                                              ? 'Focus session active'
                                              : 'Workspace ready',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: colors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Synced just now',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: colors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              pendingTasks.isNotEmpty
                                  ? pendingTasks.first.title
                                  : (notes.isNotEmpty
                                      ? notes.first.title
                                      : 'Welcome to VyNotes'),
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.45,
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              pendingTasks.isNotEmpty
                                  ? '${pendingTasks.length} pending action ${pendingTasks.length == 1 ? 'item' : 'items'} queued for today.'
                                  : (notes.isNotEmpty
                                      ? '${notes.length} notes saved in your workspace.'
                                      : 'Your workspace is ready. Capture your first thought below.'),
                              style: TextStyle(
                                fontSize: 12.5,
                                color: colors.textSecondary,
                                fontWeight: FontWeight.w400,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          // 5-Pill Quick Capture Selector
          SliverToBoxAdapter(
            child: QuickCaptureBar(
              onCaptureSelected: (mode) => _handleCaptureMode(context, mode),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 12)),

          // Bento Pulse Metrics
          SliverToBoxAdapter(
            child: Consumer(
              builder: (context, ref, _) {
                final tasks = ref.watch(tasksProvider);
                final pendingTasks =
                    tasks.where((t) => !t.isCompleted).toList();
                return TodayMetricCards(
                  taskCount: pendingTasks.length,
                  eventCount: 0,
                  reminderCount: pendingTasks.isNotEmpty ? 1 : 0,
                  onSeeAll: () => _onSelectTab(2),
                  onTapActions: () => _onSelectTab(2),
                  onTapAudio: () => _openMeetingMode(context),
                  onTapSynapse: () {
                    Navigator.push(
                      context,
                      EditorialPageRoute(
                        builder: (context) => const KnowledgeGraphScreen(),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 14)),

          // Daily Brief Card
          SliverToBoxAdapter(
            child: Consumer(
              builder: (context, ref, _) {
                final tasks = ref.watch(tasksProvider);
                final pendingTasks =
                    tasks.where((t) => !t.isCompleted).toList();
                return DailyBriefingCard(
                  headline: pendingTasks.isNotEmpty
                      ? 'Focus for today: ${pendingTasks.first.title}'
                      : 'Welcome to VyNotes! Your workspace is ready.',
                  insight: pendingTasks.isNotEmpty
                      ? 'You have ${pendingTasks.length} tasks pending completion.'
                      : 'Capture a note or record an audio meeting to populate your daily brief.',
                  onViewBriefing: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (context) => const DailyBriefingDialog(),
                    );
                  },
                );
              },
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 10)),

          // Active Thread Card (shown only if projects exist)
          Consumer(
            builder: (context, ref, _) {
              final projects = ref.watch(projectsProvider);
              if (projects.isEmpty) {
                return const SliverToBoxAdapter(child: SizedBox.shrink());
              }
              final proj = projects.first;
              return SliverToBoxAdapter(
                child: ContinueProjectCard(
                  projectName: proj.name,
                  activeTask: proj.description,
                  progress: 0.5,
                  onTap: () {
                    Navigator.push(
                      context,
                      EditorialPageRoute(
                        builder: (context) => ProjectDetailScreen(
                          projectId: proj.id,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 6)),

          // Native AdMob Banner Card (for Free tier users, suppressed for Pro)
          const SliverToBoxAdapter(
            child: AdBannerWidget(placement: 'home_dashboard'),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 6)),

          // Indexed Recent Notes List
          SliverToBoxAdapter(
            child: RecentNotesList(
              onSeeAll: () => _onSelectTab(1),
              onNoteTap: (id) {
                try {
                  final notes = ProviderScope.containerOf(
                    context,
                    listen: false,
                  ).read(notesProvider);
                  final note = notes.where((n) => n.id == id).firstOrNull;
                  if (note != null) {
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
                    return;
                  }
                } catch (_) {}
                Navigator.push(
                  context,
                  EditorialPageRoute(
                    builder: (context) => const NoteEditorScreen(),
                  ),
                );
              },
            ),
          ),

          // Bottom clearance for floating capsule dock
          const SliverToBoxAdapter(child: SizedBox(height: 110)),
        ],
      ),
    );
  }

  void _openMeetingMode(BuildContext context) {
    final isPro = ref.read(isProProvider);
    if (!isPro) {
      _showMeetingModeProGateModal(context);
      return;
    }
    Navigator.push(
      context,
      EditorialPageRoute(builder: (context) => const MeetingModeScreen()),
    );
  }

  void _showMeetingModeProGateModal(BuildContext context) {
    final colors = AppColors.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 34),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: colors.border,
            width: 0.8,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: colors.borderHighlight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            EditorialBadge(
              label: 'PRO FEATURE',
              icon: Icons.lock_rounded,
              color: colors.success,
              variant: EditorialBadgeVariant.tonal,
            ),
            const SizedBox(height: 14),
            Text(
              'Meeting Mode is available with Pro',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Capture multi-speaker conversations, transcribe audio in real-time, and extract executive summaries, decisions, and action items automatically.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    EditorialPageRoute(
                      builder: (context) => const AccountProfileScreen(),
                    ),
                  );
                },
                child: const Text(
                  'Upgrade to Pro',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Maybe Not Now',
                style: TextStyle(
                  fontSize: 13,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showScanningDialog(BuildContext context) {
    final colors = AppColors.of(context);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Center(
        child: Container(
          width: 240,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Scanning document...',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 14),
              const SkeletonBox(height: 12, borderRadius: 6),
              const SizedBox(height: 8),
              const SkeletonBox(width: 150, height: 12, borderRadius: 6),
            ],
          ),
        ),
      ),
    );
  }

  void _showTemplatesSheet(BuildContext context) {
    final colors = AppColors.of(context);
    final templates = getBuiltInNoteTemplates();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: colors.borderHighlight, width: 0.8),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
              Text(
                'NOTE TEMPLATES',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: colors.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              for (final tpl in templates) ...[
                _buildCaptureTile(
                  icon: Icons.article_outlined,
                  title: tpl.title,
                  subtitle: tpl.subtitle,
                  colors: colors,
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      EditorialPageRoute(
                        builder: (context) => NoteEditorScreen(
                          noteId: 'new',
                          initialTitle: tpl.defaultTitle,
                          initialContent: tpl.body,
                          tag: tpl.tag,
                          tagColor: colors.accent,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleCaptureMode(BuildContext context, String mode) async {
    if (mode == 'write') {
      Navigator.push(
        context,
        EditorialPageRoute(
          builder: (context) => NoteEditorScreen(
            noteId: 'new',
            initialTitle: '',
            initialContent: '',
            tag: 'NOTE',
            tagColor: AppColors.of(context).isDark
                ? AppColors.pillWriteTextDark
                : AppColors.pillWriteTextLight,
          ),
        ),
      );
    } else if (mode == 'today') {
      final tpl = getBuiltInNoteTemplates().first;
      Navigator.push(
        context,
        EditorialPageRoute(
          builder: (context) => NoteEditorScreen(
            noteId: 'new',
            initialTitle: tpl.defaultTitle,
            initialContent: tpl.body,
            tag: tpl.tag,
            tagColor: AppColors.of(context).accent,
          ),
        ),
      );
    } else if (mode == 'templates') {
      _showTemplatesSheet(context);
    } else if (mode == 'voice') {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => const VoiceCaptureSheet(),
      );
    } else if (mode == 'meeting') {
      _openMeetingMode(context);
    } else if (mode == 'list') {
      _onSelectTab(2);
    } else if (mode == 'photo') {
      try {
        final picker = ImagePicker();
        final pickedFile = await picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
        );
        if (pickedFile != null && context.mounted) {
          final now = DateTime.now();
          final timeStr =
              '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

          if (context.mounted) {
            _showScanningDialog(context);
          }

          SmartScanResult? scanResult;
          String extractedText = '';
          try {
            scanResult = await OcrService.instance.extractStructuredFromImage(
              pickedFile.path,
            );
            extractedText = scanResult.rawText;

            ApiClient.instance
                .saveScannedDocument(
                  extractedText: scanResult.rawText,
                  imageUrl: pickedFile.path,
                  structuredData: scanResult.toJson(),
                  confidenceScore: scanResult.confidenceScore,
                  documentType: scanResult.documentType,
                )
                .catchError((_) => <String, dynamic>{});
          } catch (e) {
            extractedText = '';
          }

          if (context.mounted) {
            Navigator.of(context, rootNavigator: true).pop();
          }

          if (extractedText.trim().isEmpty) {
            extractedText =
                'No text detected in image. Image saved at $timeStr.';
          }

          if (context.mounted) {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (context) => AiExtractSheet(
                imagePath: pickedFile.path,
                rawThought: extractedText,
                scanResult: scanResult,
              ),
            );
          }
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Camera access notice: $e')),
          );
        }
      }
    } else {
      try {
        final picker = ImagePicker();
        final pickedFile = await picker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 85,
        );
        if (pickedFile != null && context.mounted) {
          final now = DateTime.now();
          final timeStr =
              '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

          if (context.mounted) {
            _showScanningDialog(context);
          }

          SmartScanResult? scanResult;
          String extractedText = '';
          try {
            scanResult = await OcrService.instance.extractStructuredFromImage(
              pickedFile.path,
            );
            extractedText = scanResult.rawText;

            ApiClient.instance
                .saveScannedDocument(
                  extractedText: scanResult.rawText,
                  imageUrl: pickedFile.path,
                  structuredData: scanResult.toJson(),
                  confidenceScore: scanResult.confidenceScore,
                  documentType: scanResult.documentType,
                )
                .catchError((_) => <String, dynamic>{});
          } catch (e) {
            extractedText = '';
          }

          if (context.mounted) {
            Navigator.of(context, rootNavigator: true).pop();
          }

          if (extractedText.trim().isEmpty) {
            extractedText =
                'No text detected in image. Document scanned at $timeStr.';
          }

          if (context.mounted) {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (context) => AiExtractSheet(
                imagePath: pickedFile.path,
                rawThought: extractedText,
                scanResult: scanResult,
              ),
            );
          }
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Document scanner notice: $e')),
          );
        }
      }
    }
  }

  Widget _buildBottomNav(BuildContext context, bool isDark) {
    final colors = AppColors.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final isCompact = screenWidth < 360;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: isCompact ? 14 : 26),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: colors.isDark ? 0.90 : 0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colors.borderHighlight,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: colors.isDark ? 0.42 : 0.07),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 336),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 4,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildDockItem(
                      index: 0,
                      icon: Icons.grid_view_outlined,
                      activeIcon: Icons.grid_view_rounded,
                      label: 'Home',
                      isDark: isDark,
                      isCompact: isCompact,
                    ),
                  ),
                  Expanded(
                    child: _buildDockItem(
                      index: 1,
                      icon: Icons.description_outlined,
                      activeIcon: Icons.description_rounded,
                      label: 'Notes',
                      isDark: isDark,
                      isCompact: isCompact,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: _buildCenterActionButton(context, isDark, isCompact),
                  ),
                  Expanded(
                    child: _buildDockItem(
                      index: 2,
                      icon: Icons.check_circle_outline_rounded,
                      activeIcon: Icons.check_circle_rounded,
                      label: 'Tasks',
                      isDark: isDark,
                      isCompact: isCompact,
                    ),
                  ),
                  Expanded(
                    child: _buildAiChatDockItem(
                      isDark: isDark,
                      isCompact: isCompact,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDockItem({
    required int index,
    required IconData icon,
    IconData? activeIcon,
    required String label,
    required bool isDark,
    bool isCompact = false,
  }) {
    final colors = AppColors.of(context);
    final isSelected = _currentNavIndex == index;

    return PressableScale(
      onTap: () => _onSelectTab(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        decoration: BoxDecoration(
          color: isSelected
              ? colors.surfaceElevated
              : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? colors.borderHighlight : Colors.transparent,
            width: 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: isSelected ? 1.05 : 1.0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: Icon(
                isSelected ? (activeIcon ?? icon) : icon,
                size: 17,
                color: isSelected ? colors.textPrimary : colors.textMuted,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9.5,
                height: 1.1,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                letterSpacing: -0.1,
                color: isSelected ? colors.textPrimary : colors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAiChatDockItem({
    required bool isDark,
    bool isCompact = false,
  }) {
    final colors = AppColors.of(context);
    final isSelected = _currentNavIndex == 3;

    return PressableScale(
      onTap: () => _onSelectTab(3),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        decoration: BoxDecoration(
          color: isSelected
              ? colors.accent.withValues(alpha: colors.isDark ? 0.18 : 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? colors.accent.withValues(alpha: 0.45)
                : Colors.transparent,
            width: 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: isSelected ? 1.05 : 1.0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: Icon(
                isSelected ? Icons.forum_rounded : Icons.forum_outlined,
                size: 17,
                color: isSelected ? colors.accent : colors.textMuted,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              'Ask',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9.5,
                height: 1.1,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                letterSpacing: -0.1,
                color: isSelected ? colors.accent : colors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCenterActionButton(
    BuildContext context,
    bool isDark,
    bool isCompact,
  ) {
    final colors = AppColors.of(context);
    return PressableScale(
      onTap: () {
        HapticFeedback.mediumImpact();
        _showCaptureBottomSheet(context);
      },
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: colors.textPrimary,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: colors.isDark ? 0.30 : 0.12),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          Icons.add_rounded,
          color: colors.background,
          size: 18,
        ),
      ),
    );
  }

  void _showCaptureBottomSheet(BuildContext context) {
    final colors = AppColors.of(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            border: Border.all(
              color: colors.borderHighlight,
              width: 0.8,
            ),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                Text(
                  'QUICK CAPTURE',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.3,
                    color: colors.isDark ? colors.accent : colors.textMuted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Capture thoughts, voice, and documents',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: colors.isDark
                        ? colors.textPrimary
                        : colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                _buildCaptureTile(
                  icon: Icons.edit_note_rounded,
                  title: 'Raw Thought / Note',
                  subtitle: 'Stream of consciousness or formatted text',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      EditorialPageRoute(
                        builder: (context) => NoteEditorScreen(
                          noteId: 'new',
                          initialTitle: '',
                          initialContent: '',
                          tag: 'NOTE',
                          tagColor: colors.isDark
                              ? AppColors.pillWriteTextDark
                              : AppColors.pillWriteTextLight,
                        ),
                      ),
                    );
                  },
                  colors: colors,
                ),
                const SizedBox(height: 8),
                _buildCaptureTile(
                  icon: Icons.mic_rounded,
                  title: 'Voice Memo',
                  subtitle: 'Transcribed in real-time with action summaries',
                  onTap: () {
                    Navigator.pop(context);
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (context) => const VoiceCaptureSheet(),
                    );
                  },
                  colors: colors,
                ),
                const SizedBox(height: 8),
                _buildCaptureTile(
                  icon: Icons.graphic_eq_rounded,
                  title: 'Meeting Live Capture',
                  subtitle: 'Continuous audio recording with action items',
                  badge: 'PRO',
                  onTap: () {
                    Navigator.pop(context);
                    _openMeetingMode(context);
                  },
                  colors: colors,
                ),
                const SizedBox(height: 8),
                _buildCaptureTile(
                  icon: Icons.document_scanner_rounded,
                  title: 'Document & OCR Scan',
                  subtitle:
                      'Extract text, entities and dates from camera or files',
                  onTap: () {
                    Navigator.pop(context);
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (context) => const AiExtractSheet(
                        rawThought:
                            'Contract scan: Scope of work signed for Q4 delivery.',
                      ),
                    );
                  },
                  colors: colors,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCaptureTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required AppColorPalette colors,
    String? badge,
  }) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: colors.surfaceElevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: colors.border,
            width: 0.8,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colors.accentMuted,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: colors.isDark ? colors.accent : colors.textPrimary,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 6),
                        EditorialBadge(
                          label: badge,
                          color: colors.accent,
                          variant: EditorialBadgeVariant.solid,
                          compact: true,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: colors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
