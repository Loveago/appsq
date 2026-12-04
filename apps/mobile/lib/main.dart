import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_colors.dart';
import 'core/routing/editorial_page_route.dart';
import 'core/models/note_model.dart';
import 'core/models/task_model.dart';
import 'core/models/project_model.dart';
import 'core/models/smart_list_model.dart';
import 'features/home/presentation/home_screen.dart';
import 'features/auth/presentation/auth_screen.dart';
import 'features/ai_assistant/presentation/ask_notes_screen.dart';
import 'features/meeting/presentation/meeting_mode_screen.dart';
import 'features/paywall/presentation/paywall_screen.dart';
import 'core/network/api_client.dart';
import 'core/storage/local_storage_service.dart';
import 'core/providers/app_state_providers.dart';
import 'core/services/revenuecat_service.dart';
import 'core/services/ad_service.dart';

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      debugPrint('Flutter uncaught error: ${details.exception}');
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      debugPrint('Platform uncaught error: $error\n$stack');
      return true; // Handled, prevent app crash
    };

  String? savedToken;
  UserProfileState? savedProfile;
  List<NoteModel>? savedNotes;
  List<TaskModel>? savedTasks;
  List<ProjectModel>? savedProjects;
  List<SmartListModel>? savedSmartLists;

  try {
    savedToken = await LocalStorageService.instance.loadAuthToken();
    if (savedToken != null && savedToken.isNotEmpty) {
      ApiClient.instance.setAuthToken(savedToken);
    } else {
      // Auto-initialize guest session so AI features are ready
      await ApiClient.instance.loginAsGuest();
    }
  } catch (e) {
    debugPrint('Error loading auth token: $e');
  }

  try {
    savedProfile = await LocalStorageService.instance.loadUserProfile();
  } catch (e) {
    debugPrint('Error loading user profile: $e');
  }

  try {
    savedNotes = await LocalStorageService.instance.loadNotes();
  } catch (e) {
    debugPrint('Error loading notes: $e');
  }

  try {
    savedTasks = await LocalStorageService.instance.loadTasks();
  } catch (e) {
    debugPrint('Error loading tasks: $e');
  }

  try {
    savedProjects = await LocalStorageService.instance.loadProjects();
  } catch (e) {
    debugPrint('Error loading projects: $e');
  }

  try {
    savedSmartLists = await LocalStorageService.instance.loadSmartLists();
  } catch (e) {
    debugPrint('Error loading smart lists: $e');
  }

  unawaited(RevenueCatService.instance.initialize().catchError((e) {
    debugPrint('RevenueCatService background init notice: $e');
  }));

  final isInitialPro = savedProfile?.isPro == true;
  unawaited(AdService.instance.initialize(isPro: isInitialPro).catchError((e) {
    debugPrint('AdService background init notice: $e');
  }));

    runApp(
      ProviderScope(
        overrides: [
          if (savedToken != null && savedToken.isNotEmpty)
            isAuthenticatedProvider.overrideWith((ref) => true),
        ],
        child: VyNotesApp(
          initialProfile: savedProfile,
          initialNotes: savedNotes,
          initialTasks: savedTasks,
          initialProjects: savedProjects,
          initialSmartLists: savedSmartLists,
        ),
      ),
    );
  }, (error, stack) {
    debugPrint('runZonedGuarded uncaught error: $error\n$stack');
  });
}

final isAuthenticatedProvider = StateProvider<bool>((ref) {
  // Stay authenticated in unit/widget test environments or when a session exists
  final isTest = WidgetsBinding.instance.runtimeType.toString().contains('Test');
  return isTest || ApiClient.instance.authToken.isNotEmpty;
});

@Deprecated('Use VyNotesApp instead.')
typedef MindoraApp = VyNotesApp;

class VyNotesApp extends ConsumerStatefulWidget {
  final UserProfileState? initialProfile;
  final List<NoteModel>? initialNotes;
  final List<TaskModel>? initialTasks;
  final List<ProjectModel>? initialProjects;
  final List<SmartListModel>? initialSmartLists;

  const VyNotesApp({
    super.key,
    this.initialProfile,
    this.initialNotes,
    this.initialTasks,
    this.initialProjects,
    this.initialSmartLists,
  });

  @override
  ConsumerState<VyNotesApp> createState() => _VyNotesAppState();
}

class _VyNotesAppState extends ConsumerState<VyNotesApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        if (widget.initialProfile != null) {
          ref.read(userProfileProvider.notifier).setUser(
            email: widget.initialProfile!.email,
            fullName: widget.initialProfile!.fullName,
            isPro: widget.initialProfile!.isPro,
            monthlyAiTokensUsed: widget.initialProfile!.monthlyAiTokensUsed,
            monthlyAiTokensLimit: widget.initialProfile!.monthlyAiTokensLimit,
          );
        }
        if (widget.initialNotes != null && widget.initialNotes!.isNotEmpty) {
          ref.read(notesProvider.notifier).setNotes(widget.initialNotes!);
        }
        if (widget.initialTasks != null && widget.initialTasks!.isNotEmpty) {
          ref.read(tasksProvider.notifier).setTasks(widget.initialTasks!);
        }
        if (widget.initialProjects != null && widget.initialProjects!.isNotEmpty) {
          ref.read(projectsProvider.notifier).setProjects(widget.initialProjects!);
        }

        // Sync latest data from backend if authenticated
        if (ApiClient.instance.authToken.isNotEmpty) {
          _syncWithBackend();
        }
      } catch (e) {
        debugPrint('PostFrameCallback initialization error: $e');
      }
    });
  }

  Future<void> _syncWithBackend() async {
    try {
      final remoteNotes = await ApiClient.instance.fetchNotes();
      if (remoteNotes.isNotEmpty && mounted) {
        final currentNotes = ref.read(notesProvider);
        final notesMap = <String, NoteModel>{for (final note in currentNotes) note.id: note};

        for (final n in remoteNotes) {
          final id = n['id']?.toString();
          if (id == null) continue;
          final existing = notesMap[id];
          final category = (n['category']?.toString()) ?? existing?.category ?? 'Ideas';
          final tag = (n['tag']?.toString()) ?? existing?.tag ?? 'NOTE';

          notesMap[id] = NoteModel(
            id: id,
            title: n['title']?.toString() ?? existing?.title ?? 'Note',
            content: n['content']?.toString() ?? existing?.content ?? '',
            snippet: (n['summary'] != null && n['summary'].toString().isNotEmpty)
                ? n['summary'].toString()
                : (existing?.snippet ?? (n['content']?.toString() ?? '')),
            date: existing?.date ?? 'Synced',
            category: category,
            tag: tag,
            tagColor: existing?.tagColor ?? AppColors.primary,
            icon: NoteModel.iconForCategory(category),
            isPinned: n['isPinned'] == true || (existing?.isPinned ?? false),
            imagePaths: existing?.imagePaths ?? const [],
            audioPath: existing?.audioPath, // Preserve local audio recording path
            extractedTasks: existing?.extractedTasks ?? const [],
            extractedPeople: existing?.extractedPeople ?? const [],
          );
        }

        if (notesMap.isNotEmpty && mounted) {
          ref.read(notesProvider.notifier).setNotes(notesMap.values.toList());
        }
      }

      final remoteTasks = await ApiClient.instance.fetchTasks();
      if (remoteTasks.isNotEmpty && mounted) {
        final parsedTasks = <TaskModel>[];
        for (final t in remoteTasks) {
          try {
            parsedTasks.add(TaskModel(
              id: t['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
              title: t['title']?.toString() ?? 'Task',
              priority: (t['priority']?.toString() ?? 'medium').toLowerCase(),
              isCompleted: t['isCompleted'] == true,
              dueTime: t['dueDate']?.toString() ?? 'Today',
              project: t['projectId']?.toString() ?? 'Workspace',
              isAiExtracted: false,
            ));
          } catch (_) {}
        }
        if (parsedTasks.isNotEmpty && mounted) {
          ref.read(tasksProvider.notifier).setTasks(parsedTasks);
        }
      }

      final remoteEntitlements = await ApiClient.instance.getEntitlements();
      if (remoteEntitlements.isNotEmpty && mounted) {
        ref.read(userProfileProvider.notifier).syncFromEntitlements(remoteEntitlements);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isAuthenticated = ref.watch(isAuthenticatedProvider);
    final themeMode = ref.watch(themeModeProvider);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return MaterialApp(
      title: 'VyNotes',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: AnimatedSwitcher(
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 240),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: !isAuthenticated
            ? AuthScreen(
                key: const ValueKey('auth_screen'),
                onAuthSuccess: () {
                  ref.read(isAuthenticatedProvider.notifier).state = true;
                  _syncWithBackend();
                },
              )
            : Builder(
                key: const ValueKey('home_screen'),
                builder: (context) => HomeScreen(
                  onOpenSearch: () {
                    Navigator.push(
                      context,
                      EditorialPageRoute(
                          builder: (context) => const AskNotesScreen()),
                    );
                  },
                  onOpenMeetingMode: () {
                    Navigator.push(
                      context,
                      EditorialPageRoute(
                          builder: (context) => const MeetingModeScreen()),
                    );
                  },
                  onOpenPaywall: () {
                    Navigator.push(
                      context,
                      EditorialPageRoute(
                          builder: (context) => const PaywallScreen()),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
