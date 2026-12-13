import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/routing/editorial_page_route.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/skeleton_loader.dart';
import '../../../../core/providers/app_state_providers.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/transcription_stream_client.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../core/models/note_model.dart';
import '../../../../core/models/project_model.dart';
import '../../notes/presentation/note_editor_screen.dart';

class AskNotesScreen extends StatelessWidget {
  final Function(String noteId)? onSourceNoteTap;
  final VoidCallback? onBack;
  final double bottomPadding;

  const AskNotesScreen({
    super.key,
    this.onSourceNoteTap,
    this.onBack,
    this.bottomPadding = 0,
  });

  @override
  Widget build(BuildContext context) {
    try {
      ProviderScope.containerOf(context, listen: false);
      return _AskNotesScreenView(
        onSourceNoteTap: onSourceNoteTap,
        onBack: onBack,
        bottomPadding: bottomPadding,
      );
    } catch (_) {
      return ProviderScope(
        child: _AskNotesScreenView(
          onSourceNoteTap: onSourceNoteTap,
          onBack: onBack,
          bottomPadding: bottomPadding,
        ),
      );
    }
  }
}

class _ChatMessage {
  final String text;
  final bool isUser;
  final bool isAudio;
  final String? audioPath;
  final int? audioDurationSec;
  final String? groundedAccuracy;
  final List<({String title, String tag, String? noteId})>? sources;
  final List<Map<String, dynamic>>? toolCalls;
  final String? createdNoteId;
  final String? reasoning;

  _ChatMessage({
    required this.text,
    required this.isUser,
    this.isAudio = false,
    this.audioPath,
    this.audioDurationSec,
    this.groundedAccuracy,
    this.sources,
    this.toolCalls,
    this.createdNoteId,
    this.reasoning,
  });
}

class _AskNotesScreenView extends ConsumerStatefulWidget {
  final Function(String noteId)? onSourceNoteTap;
  final VoidCallback? onBack;
  final double bottomPadding;

  const _AskNotesScreenView({
    this.onSourceNoteTap,
    this.onBack,
    this.bottomPadding = 0,
  });

  @override
  ConsumerState<_AskNotesScreenView> createState() => _AskNotesScreenViewState();
}

class _AskNotesScreenViewState extends ConsumerState<_AskNotesScreenView> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isSynthesizing = false;
  bool _isRecordingVoice = false;
  bool _isLoadingConversation = false;
  String? _transcriptionError;

  // Live streaming transcription state
  TranscriptionStreamClient? _streamClient;
  StreamSubscription<String>? _partialSub;
  StreamSubscription<String>? _finalSub;
  StreamSubscription<String>? _limitSub;
  Timer? _recordingTimer;
  int _recordingElapsedSeconds = 0;
  String _liveTranscript = '';

  // Streaming AI response & thinking stage state
  CancelToken? _currentCancelToken;
  String _currentThinkingStage = 'preparing';
  String _currentThinkingMessage = 'Preparing request...';
  String _streamingReasoning = '';
  String _streamingAnswer = '';
  bool _isReasoningExpanded = false;

  final List<({String category, String prompt, Color color})> _suggestedPrompts = const [
    (category: 'SUMMARY', prompt: 'Summarize my recent thoughts', color: AppColors.primary),
    (category: 'CREATE', prompt: 'Create a note for my project planning', color: AppColors.emerald),
    (category: 'TASKS', prompt: 'What tasks do I have pending?', color: AppColors.amber),
  ];

  final List<_ChatMessage> _messages = [];
  String? _currentConversationId;
  String _currentConversationTitle = 'Ask Notes';
  List<Map<String, dynamic>> _savedConversations = [];

  @override
  void initState() {
    super.initState();
    _loadConversations();
  }

  Future<void> _loadConversations() async {
    final cached = await LocalStorageService.instance.loadAiConversations();
    if (cached != null && cached.isNotEmpty && mounted) {
      setState(() {
        _savedConversations = cached;
      });
    }

    final remote = await ApiClient.instance.getConversations();
    if (remote.isNotEmpty && mounted) {
      setState(() {
        _savedConversations = remote;
      });
      LocalStorageService.instance.saveAiConversations(remote);
    }
  }

  void _startNewConversation() {
    setState(() {
      _currentConversationId = null;
      _currentConversationTitle = 'Ask Notes';
      _messages.clear();
    });
  }

  void _openConversationHistorySheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final colors = AppColors.of(context);
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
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
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.borderHighlight,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'CONVERSATIONS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: colors.textPrimary,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _startNewConversation();
                      },
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('New Chat', style: TextStyle(fontSize: 12)),
                      style: TextButton.styleFrom(
                        foregroundColor: colors.accent,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: colors.accentMuted,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.shield_outlined, size: 13, color: colors.accent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Conversations are private & automatically retained for 30 days.',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_savedConversations.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'No previous conversations yet.',
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.textMuted,
                        ),
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 380),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _savedConversations.length,
                      separatorBuilder: (context, _) => Divider(
                        color: colors.border,
                        height: 1,
                      ),
                      itemBuilder: (context, index) {
                        final conv = _savedConversations[index];
                        final id = conv['id']?.toString() ?? '';
                        final title = conv['title']?.toString() ?? 'Conversation';
                        final isSelected = id == _currentConversationId;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          leading: Icon(
                            isSelected ? Icons.chat_bubble_rounded : Icons.chat_bubble_outline_rounded,
                            size: 18,
                            color: isSelected ? colors.accent : colors.textMuted,
                          ),
                          title: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              color: colors.textPrimary,
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, size: 16),
                            color: colors.textMuted,
                            onPressed: () async {
                              final navigator = Navigator.of(context);
                              await ApiClient.instance.deleteConversation(id);
                              if (!mounted) return;
                              setState(() {
                                _savedConversations.removeWhere((c) => c['id'] == id);
                                if (_currentConversationId == id) {
                                  _startNewConversation();
                                }
                              });
                              LocalStorageService.instance.saveAiConversations(_savedConversations);
                              navigator.pop();
                            },
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            _selectAndLoadConversation(id, title);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _selectAndLoadConversation(String id, String title) async {
    setState(() {
      _currentConversationId = id;
      _currentConversationTitle = title;
      _messages.clear();
      _isLoadingConversation = true;
      _transcriptionError = null;
    });

    // 1. Instant load from local cache if available
    final cached = await LocalStorageService.instance.loadConversationMessages(id);
    if (cached != null && cached.isNotEmpty && mounted && _currentConversationId == id) {
      final loaded = _parseMessagesFromRaw(cached);
      setState(() {
        _messages.clear();
        _messages.addAll(loaded);
      });
      _scrollToBottom();
    }

    // 2. Fetch authoritative conversation messages from backend
    final conv = await ApiClient.instance.getConversation(id);
    if (!mounted || _currentConversationId != id) return;

    if (conv != null && conv['messages'] is List) {
      final rawList = List<Map<String, dynamic>>.from(
        (conv['messages'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
      );
      final loaded = _parseMessagesFromRaw(rawList);
      setState(() {
        _messages.clear();
        _messages.addAll(loaded);
        _isLoadingConversation = false;
      });
      LocalStorageService.instance.saveConversationMessages(id, rawList);
      _scrollToBottom();
    } else {
      setState(() {
        _isLoadingConversation = false;
      });
    }
  }

  List<_ChatMessage> _parseMessagesFromRaw(List<Map<String, dynamic>> rawList) {
    final notes = ref.read(notesProvider);
    final loaded = <_ChatMessage>[];

    for (final m in rawList) {
      final role = m['role']?.toString() ?? 'user';
      final isUser = role == 'user';
      final text = m['content']?.toString() ?? '';
      final metadata = m['metadata'] is Map ? Map<String, dynamic>.from(m['metadata'] as Map) : null;
      final isAudio = metadata?['isAudio'] == true;
      final audioPath = metadata?['audioPath']?.toString();
      final audioDurationSec = metadata?['durationSec'] is num
          ? (metadata!['durationSec'] as num).toInt()
          : null;

      final citedIds = (m['citedNoteIds'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
      final toolCalls = (m['toolCalls'] as List<dynamic>?)
          ?.map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      final sources = <({String title, String tag, String? noteId})>[];
      if (metadata?['sources'] is List) {
        for (final s in metadata!['sources']) {
          if (s is Map) {
            sources.add((
              title: s['title']?.toString() ?? 'Saved Note',
              tag: s['tag']?.toString() ?? 'NOTE',
              noteId: s['id']?.toString(),
            ));
          }
        }
      }
      if (sources.isEmpty) {
        for (final cid in citedIds) {
          final match = notes.where((n) => n.id == cid).firstOrNull;
          if (match != null) {
            sources.add((title: match.title, tag: match.tag, noteId: match.id));
          } else {
            sources.add((title: 'Saved Note', tag: 'NOTE', noteId: cid));
          }
        }
      }

      loaded.add(_ChatMessage(
        text: text,
        isUser: isUser,
        isAudio: isAudio,
        audioPath: audioPath,
        audioDurationSec: audioDurationSec,
        groundedAccuracy: !isUser
            ? (sources.isNotEmpty
                ? 'Grounded in ${sources.length} ${sources.length == 1 ? 'note' : 'notes'}'
                : 'General response')
            : null,
        sources: sources.isNotEmpty ? sources : null,
        toolCalls: toolCalls,
      ));
    }
    return loaded;
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    _recordingTimer?.cancel();
    _partialSub?.cancel();
    _finalSub?.cancel();
    _limitSub?.cancel();
    _streamClient?.dispose();
    if (_isRecordingVoice) {
      AudioRecordingService.instance.stopRecording();
    }
    _currentCancelToken?.cancel();
    super.dispose();
  }

  Future<void> _startVoiceRecording() async {
    setState(() {
      _transcriptionError = null;
      _liveTranscript = '';
      _recordingElapsedSeconds = 0;
    });

    try {
      final session = await ApiClient.instance.createTranscriptionSession();
      final isAllowed = session['allowed'] == true;
      if (!isAllowed) {
        if (mounted) {
          setState(() {
            _transcriptionError = session['message']?.toString() ?? "Monthly transcription limit reached. Upgrade to Pro for elevated limits.";
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(session['message']?.toString() ?? "Monthly transcription limit reached."),
              action: SnackBarAction(
                label: 'Upgrade',
                textColor: AppColors.primary,
                onPressed: () => Navigator.pushNamed(context, '/paywall'),
              ),
            ),
          );
        }
        return;
      }

      final sessionId = session['sessionId'] as String? ?? 'sess_chat_${DateTime.now().millisecondsSinceEpoch}';
      final streamingToken = session['token'] as String?;

      _streamClient = TranscriptionStreamClient(
        baseUrl: ApiClient.instance.currentBaseUrl,
        streamingToken: streamingToken,
        token: ApiClient.instance.authToken,
        sessionId: sessionId,
        enableSpeakerDiarization: false,
      );

      _partialSub = _streamClient!.partialTranscriptStream.listen((text) {
        if (mounted && text.isNotEmpty) {
          setState(() {
            _liveTranscript = text;
          });
        }
      });

      _finalSub = _streamClient!.finalTurnStream.listen((text) {
        if (mounted && text.isNotEmpty) {
          setState(() {
            _liveTranscript = text;
          });
        }
      });

      _limitSub = _streamClient!.limitReachedStream.listen((msg) {
        if (mounted) {
          setState(() {
            _transcriptionError = msg;
          });
        }
      });

      final connected = await _streamClient!.connect();
      if (!connected) {
        if (mounted) {
          setState(() {
            _transcriptionError = 'Unable to establish streaming connection.';
          });
        }
        return;
      }

      await AudioRecordingService.instance.startStreamingRecording(
        onAudioChunk: (chunk) {
          _streamClient?.sendAudioChunk(chunk);
        },
      );

      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (mounted) {
          setState(() {
            _recordingElapsedSeconds++;
          });
        }
      });

      if (mounted) {
        setState(() {
          _isRecordingVoice = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _transcriptionError = 'Error starting audio recording: $e';
        });
      }
    }
  }

  Future<void> _cancelVoiceRecording() async {
    _recordingTimer?.cancel();
    _partialSub?.cancel();
    _finalSub?.cancel();
    _limitSub?.cancel();
    _streamClient?.dispose();
    _streamClient = null;

    final result = await AudioRecordingService.instance.stopRecording();
    if (result?.filePath != null) {
      try {
        final f = File(result!.filePath);
        if (f.existsSync()) f.deleteSync();
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _isRecordingVoice = false;
        _liveTranscript = '';
        _recordingElapsedSeconds = 0;
      });
    }
  }

  Future<void> _stopAndEditRecording() async {
    _recordingTimer?.cancel();
    _partialSub?.cancel();
    _finalSub?.cancel();
    _limitSub?.cancel();
    _streamClient?.dispose();
    _streamClient = null;

    await AudioRecordingService.instance.stopRecording();
    final capturedText = _liveTranscript.trim();

    if (mounted) {
      setState(() {
        _isRecordingVoice = false;
        _recordingElapsedSeconds = 0;
        if (capturedText.isNotEmpty) {
          _textController.text = capturedText;
          _textController.selection = TextSelection.fromPosition(
            TextPosition(offset: capturedText.length),
          );
        }
      });
    }
  }

  Future<void> _stopAndSendRecording() async {
    _recordingTimer?.cancel();
    _partialSub?.cancel();
    _finalSub?.cancel();
    _limitSub?.cancel();
    _streamClient?.dispose();
    _streamClient = null;

    final result = await AudioRecordingService.instance.stopRecording();
    final audioPath = result?.filePath;
    final durSec = result?.duration.inSeconds ?? _recordingElapsedSeconds;
    final capturedText = _liveTranscript.trim();

    if (mounted) {
      setState(() {
        _isRecordingVoice = false;
        _recordingElapsedSeconds = 0;
        _liveTranscript = '';
      });
    }

    if (capturedText.isNotEmpty) {
      _sendMessage(
        capturedText,
        isAudio: true,
        audioPath: audioPath,
        durationSec: durSec,
      );
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No speech detected in audio. Please speak clearly.'),
            duration: Duration(milliseconds: 2000),
          ),
        );
      }
    }
  }

  Future<void> _toggleVoiceRecording() async {
    if (_isRecordingVoice) {
      await _stopAndEditRecording();
    } else {
      await _startVoiceRecording();
    }
  }

  void _cancelGeneration() {
    _currentCancelToken?.cancel('User cancelled request');
    setState(() {
      _isSynthesizing = false;
      _streamingReasoning = '';
      _streamingAnswer = '';
    });
  }

  Future<void> _sendMessage(
    String query, {
    bool isAudio = false,
    String? audioPath,
    int? durationSec,
  }) async {
    if (query.trim().isEmpty) return;
    if (_isSynthesizing) return; // Prevent duplicate submissions

    final userText = query.trim();

    setState(() {
      _messages.add(_ChatMessage(
        text: userText,
        isUser: true,
        isAudio: isAudio,
        audioPath: audioPath,
        audioDurationSec: durationSec,
      ));
      _textController.clear();
      _isSynthesizing = true;
      _currentThinkingStage = 'preparing';
      _currentThinkingMessage = 'Preparing request...';
      _streamingReasoning = '';
      _streamingAnswer = '';
      _isReasoningExpanded = false;
      _transcriptionError = null;
    });

    _scrollToBottom();

    _currentCancelToken = CancelToken();

    final accentColor = AppColors.of(context).accent;
    final notes = ref.read(notesProvider);
    final tasks = ref.read(tasksProvider);
    final reminders = ref.read(remindersProvider);
    final projects = ref.read(projectsProvider);
    final metadata = <String, dynamic>{
      if (isAudio) 'isAudio': true,
      if (isAudio && audioPath != null) 'audioPath': audioPath,
      if (isAudio && durationSec != null) 'durationSec': durationSec,
      'localTasks': tasks
          .take(40)
          .map((t) => {
                'id': t.id,
                'title': t.title,
                'priority': t.priority,
                'dueTime': t.dueTime,
                'isCompleted': t.isCompleted,
                'project': t.project,
              })
          .toList(),
      'localReminders': reminders
          .take(25)
          .map((r) => {'id': r.id, 'title': r.title, 'status': r.status})
          .toList(),
      'localProjects': projects
          .take(20)
          .map((p) => {'id': p.id, 'name': p.name})
          .toList(),
    };

    bool streamSucceeded = false;
    Map<String, dynamic>? finalResult;

    try {
      await ApiClient.instance.chatWithAssistantStream(
        message: userText,
        conversationId: _currentConversationId,
        localNotes: notes,
        metadata: metadata,
        cancelToken: _currentCancelToken,
        onStage: (stage, message) {
          if (mounted) {
            setState(() {
              _currentThinkingStage = stage;
              _currentThinkingMessage = message;
            });
            _scrollToBottom();
          }
        },
        onReasoning: (reasoning) {
          if (mounted) {
            setState(() {
              _streamingReasoning += reasoning;
            });
            _scrollToBottom();
          }
        },
        onChunk: (chunk) {
          if (mounted) {
            setState(() {
              _currentThinkingStage = 'generating';
              _streamingAnswer += chunk;
            });
            _scrollToBottom();
          }
        },
        onDone: (result) {
          streamSucceeded = true;
          finalResult = result;
        },
        onError: (err) {
          debugPrint('chatWithAssistantStream error: $err');
        },
      );
    } catch (e) {
      debugPrint('chatWithAssistantStream exception: $e');
    }

    if (!mounted) return;

    if (_currentCancelToken?.isCancelled == true) {
      setState(() {
        _isSynthesizing = false;
      });
      return;
    }

    // Fall back to standard chatWithAssistant if stream did not complete cleanly
    if (!streamSucceeded || finalResult == null) {
      finalResult = await ApiClient.instance.chatWithAssistant(
        message: userText,
        conversationId: _currentConversationId,
        localNotes: notes,
        metadata: metadata,
      );
    }

    final answer = (finalResult?['answer'] as String?)?.isNotEmpty == true
        ? finalResult!['answer'] as String
        : (_streamingAnswer.isNotEmpty ? _streamingAnswer : 'I am ready to help organize your notes and thoughts.');

    final convId = finalResult?['conversationId']?.toString();
    if (convId != null && convId.isNotEmpty) {
      _currentConversationId = convId;
    }

    final citedIds = (finalResult?['citedNoteIds'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
    final actionsExecuted = (finalResult?['actionsExecuted'] as List<dynamic>?)
            ?.map((e) => Map<String, dynamic>.from(e as Map))
            .toList() ??
        [];

    String? createdNoteId;

    // Apply executed actions to local Riverpod providers
    for (final act in actionsExecuted) {
      final tool = act['tool']?.toString();
      final params = act['parameters'] is Map ? act['parameters'] as Map : {};
      final res = act['result'] is Map ? act['result'] as Map : {};

      if (tool == 'create_note') {
        final title = params['title']?.toString() ?? 'AI Note';
        final content = params['content']?.toString() ?? userText;
        final snippet = content.length > 80 ? '${content.substring(0, 80)}...' : content;
        createdNoteId = res['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString();

        final newNote = NoteModel(
          id: createdNoteId,
          title: title,
          content: content,
          snippet: snippet,
          date: 'Just now',
          category: params['category']?.toString() ?? 'Ideas',
          tag: 'NOTE',
          tagColor: accentColor,
          icon: Icons.description_outlined,
        );
        ref.read(notesProvider.notifier).addNote(newNote);
        HapticFeedback.lightImpact();
      } else if (tool == 'update_note') {
        final targetId = (params['noteId'] ?? res['id'] ?? res['noteId'])?.toString();
        final targetTitle = params['targetTitle']?.toString();
        final currentNotes = ref.read(notesProvider);
        final match = currentNotes.where((n) {
          if (targetId != null && targetId.isNotEmpty && n.id == targetId) return true;
          if (targetTitle != null && targetTitle.isNotEmpty) {
            return n.title.toLowerCase().contains(targetTitle.toLowerCase());
          }
          return false;
        }).firstOrNull;
        if (match != null) {
          final nextTitle = params['title']?.toString() ?? res['title']?.toString() ?? match.title;
          var nextContent = match.content;
          if (params['content'] is String) {
            nextContent = params['content'].toString();
          } else if (params['appendContent'] is String && params['appendContent'].toString().trim().isNotEmpty) {
            final extra = params['appendContent'].toString().trim();
            nextContent = nextContent.isNotEmpty ? '$nextContent\n\n$extra' : extra;
          }
          final nextSnippet = nextContent.length > 80 ? '${nextContent.substring(0, 80)}...' : nextContent;
          ref.read(notesProvider.notifier).updateNote(
                match.copyWith(
                  title: nextTitle,
                  content: nextContent,
                  snippet: nextSnippet,
                  date: 'Just now',
                  category: params['category']?.toString() ?? match.category,
                  isPinned: params['isPinned'] is bool ? params['isPinned'] as bool : match.isPinned,
                ),
              );
          createdNoteId = match.id;
          HapticFeedback.lightImpact();
        }
      } else if (tool == 'delete_note' || tool == 'archive_note') {
        final targetId = (params['noteId'] ?? res['noteId'])?.toString();
        final targetTitle = params['targetTitle']?.toString();
        final currentNotes = ref.read(notesProvider);
        final match = currentNotes.where((n) {
          if (targetId != null && targetId.isNotEmpty && n.id == targetId) return true;
          if (targetTitle != null && targetTitle.isNotEmpty) {
            return n.title.toLowerCase().contains(targetTitle.toLowerCase());
          }
          return false;
        }).firstOrNull;
        if (match != null) {
          ref.read(notesProvider.notifier).deleteNote(match.id);
          HapticFeedback.lightImpact();
        }
      } else if (tool == 'pin_note') {
        final targetId = (params['noteId'] ?? res['noteId'])?.toString();
        final targetTitle = params['targetTitle']?.toString();
        final currentNotes = ref.read(notesProvider);
        final match = currentNotes.where((n) {
          if (targetId != null && targetId.isNotEmpty && n.id == targetId) return true;
          if (targetTitle != null && targetTitle.isNotEmpty) {
            return n.title.toLowerCase().contains(targetTitle.toLowerCase());
          }
          return false;
        }).firstOrNull;
        if (match != null) {
          final desiredPin = params['isPinned'] is bool ? params['isPinned'] as bool : !match.isPinned;
          ref.read(notesProvider.notifier).updateNote(match.copyWith(isPinned: desiredPin));
          HapticFeedback.lightImpact();
        }
      } else if (tool == 'create_task') {
        final title = params['title']?.toString() ?? 'New Task';
        ref.read(tasksProvider.notifier).addExtractedTasks(
          [
            {
              'title': title,
              'priority': params['priority']?.toString() ?? 'MEDIUM',
              'dueDate': params['dueTimeStr']?.toString() ?? 'Tomorrow',
            }
          ],
          project: params['projectId']?.toString() ?? 'Workspace',
          sourceNote: 'Ask Notes',
        );
        HapticFeedback.lightImpact();
      } else if (tool == 'update_task') {
        final taskId = (params['id'] ?? res['id'])?.toString();
        final targetTitle = params['targetTitle']?.toString();
        final currentTasks = ref.read(tasksProvider);
        final match = currentTasks.where((t) {
          if (taskId != null && taskId.isNotEmpty && t.id == taskId) return true;
          if (targetTitle != null && targetTitle.isNotEmpty) {
            return t.title.toLowerCase().contains(targetTitle.toLowerCase());
          }
          return false;
        }).firstOrNull;
        if (match != null) {
          ref.read(tasksProvider.notifier).updateTask(
                match.copyWith(
                  title: params['title']?.toString() ?? match.title,
                  priority: params['priority']?.toString().toLowerCase() ?? match.priority,
                  dueTime: params['dueTimeStr']?.toString() ?? match.dueTime,
                  isCompleted: params['isCompleted'] is bool ? params['isCompleted'] as bool : match.isCompleted,
                ),
              );
          HapticFeedback.lightImpact();
        }
      } else if (tool == 'complete_task') {
        final taskId = (params['id'] ?? res['id'])?.toString();
        final targetTitle = params['targetTitle']?.toString();
        final currentTasks = ref.read(tasksProvider);
        final match = currentTasks.where((t) {
          if (taskId != null && taskId.isNotEmpty && t.id == taskId) return true;
          if (targetTitle != null && targetTitle.isNotEmpty) {
            return t.title.toLowerCase().contains(targetTitle.toLowerCase());
          }
          return false;
        }).firstOrNull;
        if (match != null) {
          ref.read(tasksProvider.notifier).setTaskCompleted(match.id, true);
          HapticFeedback.lightImpact();
        }
      } else if (tool == 'delete_task') {
        final taskId = (params['id'] ?? res['id'])?.toString();
        final targetTitle = params['targetTitle']?.toString();
        final currentTasks = ref.read(tasksProvider);
        final match = currentTasks.where((t) {
          if (taskId != null && taskId.isNotEmpty && t.id == taskId) return true;
          if (targetTitle != null && targetTitle.isNotEmpty) {
            return t.title.toLowerCase().contains(targetTitle.toLowerCase());
          }
          return false;
        }).firstOrNull;
        if (match != null) {
          ref.read(tasksProvider.notifier).deleteTask(match.id);
          HapticFeedback.lightImpact();
        }
      } else if (tool == 'create_reminder') {
        final title = params['title']?.toString() ?? 'Reminder';
        final now = DateTime.now();
        final remindAt = DateTime.tryParse(params['dueAt']?.toString() ?? '') ??
            now.add(const Duration(hours: 24));
        ref.read(remindersProvider.notifier).addReminder(
              title: title,
              remindAt: remindAt,
            );
        HapticFeedback.lightImpact();
      } else if (tool == 'delete_reminder') {
        final reminderId = (params['id'] ?? res['id'])?.toString();
        final targetTitle = params['targetTitle']?.toString();
        final currentReminders = ref.read(remindersProvider);
        final match = currentReminders.where((r) {
          if (reminderId != null && reminderId.isNotEmpty && r.id == reminderId) return true;
          if (targetTitle != null && targetTitle.isNotEmpty) {
            return r.title.toLowerCase().contains(targetTitle.toLowerCase());
          }
          return false;
        }).firstOrNull;
        if (match != null) {
          ref.read(remindersProvider.notifier).deleteReminder(match.id);
          HapticFeedback.lightImpact();
        }
      } else if (tool == 'create_project') {
        final name = params['name']?.toString() ?? 'New Project';
        ref.read(projectsProvider.notifier).addProject(
              ProjectModel(
                id: res['id']?.toString() ?? 'proj_${DateTime.now().millisecondsSinceEpoch}',
                name: name,
                description: params['description']?.toString() ?? '',
                colorHex: '#5E6AD2',
                icon: 'folder',
                aiSummary: 'Project initialized via Ask Notes.',
                noteCount: 0,
                taskCount: 0,
                meetingCount: 0,
              ),
            );
        HapticFeedback.lightImpact();
      } else if (tool == 'delete_project') {
        final projectId = (params['id'] ?? res['id'])?.toString();
        final targetName = params['targetName']?.toString();
        final currentProjects = ref.read(projectsProvider);
        final match = currentProjects.where((p) {
          if (projectId != null && projectId.isNotEmpty && p.id == projectId) return true;
          if (targetName != null && targetName.isNotEmpty) {
            return p.name.toLowerCase().contains(targetName.toLowerCase());
          }
          return false;
        }).firstOrNull;
        if (match != null) {
          ref.read(projectsProvider.notifier).deleteProject(match.id);
          HapticFeedback.lightImpact();
        }
      } else if (tool == 'create_list') {
        final title = params['title']?.toString() ?? 'Checklist';
        final items = params['items'] is List
            ? (params['items'] as List).map((i) => i.toString()).toList()
            : <String>[];
        if (items.isNotEmpty) {
          ref.read(smartListsProvider.notifier).generateAiList(title, items);
          HapticFeedback.lightImpact();
        }
      } else if (tool == 'open_note') {
        final noteId = (params['noteId'] ?? res['noteId'])?.toString();
        final targetTitle = params['targetTitle']?.toString();
        final currentNotes = ref.read(notesProvider);
        final target = currentNotes.where((n) {
          if (noteId != null && noteId.isNotEmpty && n.id == noteId) return true;
          if (targetTitle != null && targetTitle.isNotEmpty) {
            return n.title.toLowerCase().contains(targetTitle.toLowerCase());
          }
          return false;
        }).firstOrNull;
        if (target != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              Navigator.push(
                context,
                EditorialPageRoute(
                  builder: (context) => NoteEditorScreen(
                    noteId: target.id,
                    initialTitle: target.title,
                    initialContent: target.content,
                    tag: target.tag,
                    tagColor: target.tagColor,
                  ),
                ),
              );
            }
          });
        }
      }
    }

    // Authoritatively track token usage
    final tokensUsed = (finalResult?['tokensUsed'] is num)
        ? (finalResult!['tokensUsed'] as num).toInt()
        : int.tryParse(finalResult?['tokensUsed']?.toString() ?? '0') ?? 0;
    if (tokensUsed > 0) {
      ref.read(userProfileProvider.notifier).consumeTokens(tokensUsed);
    }

    _loadConversations();
    ApiClient.instance.getEntitlements().then((ent) {
      if (mounted && ent.isNotEmpty) {
        ref.read(userProfileProvider.notifier).syncFromEntitlements(ent);
      }
    }).catchError((_) {});

    final sources = <({String title, String tag, String? noteId})>[];
    if (finalResult?['sources'] is List) {
      for (final s in finalResult!['sources']) {
        if (s is Map) {
          sources.add((
            title: s['title']?.toString() ?? 'Saved Note',
            tag: s['tag']?.toString() ?? 'NOTE',
            noteId: s['id']?.toString(),
          ));
        }
      }
    }
    if (sources.isEmpty) {
      for (final id in citedIds) {
        final match = notes.where((n) => n.id == id).firstOrNull;
        if (match != null) {
          sources.add((title: match.title, tag: match.tag, noteId: match.id));
        }
      }
    }

    setState(() {
      _isSynthesizing = false;
      _messages.add(
        _ChatMessage(
          text: answer,
          isUser: false,
          groundedAccuracy: sources.isNotEmpty
              ? 'Grounded in ${sources.length} ${sources.length == 1 ? 'note' : 'notes'}'
              : 'General response',
          sources: sources,
          toolCalls: actionsExecuted.isNotEmpty ? actionsExecuted : null,
          createdNoteId: createdNoteId,
          reasoning: _streamingReasoning.isNotEmpty ? _streamingReasoning : null,
        ),
      );
      _streamingReasoning = '';
      _streamingAnswer = '';
    });

    // Save to local cache
    if (_currentConversationId != null) {
      final rawToCache = _messages.map((m) => {
        'role': m.isUser ? 'user' : 'assistant',
        'content': m.text,
        'citedNoteIds': m.sources?.map((s) => s.noteId).whereType<String>().toList(),
        'toolCalls': m.toolCalls,
        'metadata': {
          if (m.isAudio) 'isAudio': true,
          if (m.audioPath != null) 'audioPath': m.audioPath,
          if (m.audioDurationSec != null) 'durationSec': m.audioDurationSec,
        },
      }).toList();
      LocalStorageService.instance.saveConversationMessages(_currentConversationId!, rawToCache);
    }

    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    final notesCount = ref.watch(notesProvider).length;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: (widget.onBack != null || Navigator.canPop(context))
            ? IconButton(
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
                onPressed: () {
                  if (widget.onBack != null) {
                    widget.onBack!();
                  } else {
                    Navigator.maybePop(context);
                  }
                },
              )
            : null,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: colors.accentMuted,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.auto_awesome_outlined, color: colors.accent, size: 16),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _currentConversationTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  '$notesCount notes • Grounded answers from your notes',
                  style: TextStyle(
                    fontSize: 10,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
        centerTitle: false,
        actions: [
          IconButton(
            onPressed: _openConversationHistorySheet,
            icon: Icon(
              Icons.history_rounded,
              color: colors.textSecondary,
              size: 20,
            ),
            tooltip: 'Conversation history',
          ),
          IconButton(
            onPressed: _startNewConversation,
            icon: Icon(
              Icons.edit_note_rounded,
              color: colors.textSecondary,
              size: 21,
            ),
            tooltip: 'New conversation',
          ),
        ],
      ),
      body: Column(
        children: [
          // Categorized Query Chips
          Container(
            height: 38,
            margin: const EdgeInsets.only(top: 6, bottom: 8),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: _suggestedPrompts.length,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final item = _suggestedPrompts[index];
                return PressableScale(
                  onTap: () => _sendMessage(item.prompt),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: colors.border,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            item.category,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 8.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              color: item.color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          item.prompt,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          Expanded(
            child: _isLoadingConversation && _messages.isEmpty
                ? const ShimmerListPlaceholder(itemCount: 3)
                : _messages.isEmpty && !_isSynthesizing
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: colors.border),
                          ),
                          child: Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: colors.textPrimary,
                            size: 24,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: colors.borderHighlight,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            'Ask Notes',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.7,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Ask VyNotes Anything',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 40),
                          child: Text(
                            'Ask general questions or query your notes and voice recordings in real time.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textMuted,
                              height: 1.4,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final preset in const [
                              'Summarize my week',
                              'Open action items',
                              'Recent decisions',
                            ])
                              ActionChip(
                                label: Text(
                                  preset,
                                  style: TextStyle(fontSize: 11.5, color: colors.textPrimary),
                                ),
                                backgroundColor: colors.surface,
                                side: BorderSide(color: colors.border),
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  _sendMessage(preset);
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(100),
                            border: Border.all(
                              color: colors.border,
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.lock_clock_outlined, size: 12, color: colors.textMuted),
                              const SizedBox(width: 5),
                              Text(
                                '30-day auto retention • Private & isolated',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: colors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                    physics: const BouncingScrollPhysics(),
                    itemCount: _messages.length + (_isSynthesizing ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _messages.length) {
                        return _buildSynthesizingIndicator(colors);
                      }
                      final message = _messages[index];
                      if (message.isUser) {
                        return _buildUserBubble(message, colors);
                      } else {
                        return _buildAiBubble(message, colors);
                      }
                    },
                  ),
          ),

          if (_isRecordingVoice)
            _buildLiveRecordingBar(colors),

          if (_transcriptionError != null)
            _buildTranscriptionErrorBanner(colors),

          // Query Input Bar
          Container(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 10 + widget.bottomPadding),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(
                top: BorderSide(
                  color: colors.border,
                  width: 0.8,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              bottom: widget.bottomPadding == 0,
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(100),
                        border: Border.all(
                          color: colors.border,
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _textController,
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                hintText: _isSynthesizing
                                    ? 'Generating answer...'
                                    : 'Ask anything about your notes...',
                                hintStyle: TextStyle(
                                  color: colors.textMuted,
                                  fontSize: 13,
                                ),
                                border: InputBorder.none,
                              ),
                              onSubmitted: (val) {
                                if (!_isSynthesizing) _sendMessage(val);
                              },
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              _isRecordingVoice ? Icons.stop_circle_rounded : Icons.mic_rounded,
                              size: 20,
                              color: _isRecordingVoice ? colors.danger : colors.accent,
                            ),
                            visualDensity: VisualDensity.compact,
                            onPressed: _toggleVoiceRecording,
                            tooltip: _isRecordingVoice ? 'Stop recording & edit' : 'Speak to ask',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  PressableScale(
                    onTap: () {
                      if (_isSynthesizing) {
                        _cancelGeneration();
                      } else {
                        _sendMessage(_textController.text);
                      }
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _isSynthesizing ? colors.danger : colors.accent,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _isSynthesizing ? Icons.stop_rounded : Icons.arrow_upward_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTranscriptionErrorBanner(AppColorPalette colors) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colors.danger.withValues(alpha: colors.isDark ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.danger.withValues(alpha: 0.35), width: 0.8),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 16, color: colors.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _transcriptionError!,
              style: TextStyle(fontSize: 12, color: colors.danger, fontWeight: FontWeight.w500),
            ),
          ),
          IconButton(
            icon: Icon(Icons.close_rounded, size: 16, color: colors.danger),
            visualDensity: VisualDensity.compact,
            tooltip: 'Dismiss',
            onPressed: () {
              setState(() {
                _transcriptionError = null;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLiveRecordingBar(AppColorPalette colors) {
    final mins = (_recordingElapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_recordingElapsedSeconds % 60).toString().padLeft(2, '0');
    final timerStr = '$mins:$secs';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colors.danger.withValues(alpha: 0.4),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: colors.danger,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'LIVE RECORDING ($timerStr)',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: colors.danger,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                color: colors.textMuted,
                visualDensity: VisualDensity.compact,
                tooltip: 'Cancel Recording',
                onPressed: _cancelVoiceRecording,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 40, maxHeight: 100),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colors.border,
                width: 0.8,
              ),
            ),
            child: SingleChildScrollView(
              child: Text(
                _liveTranscript.isNotEmpty
                    ? _liveTranscript
                    : 'Listening... Speak your prompt or question.',
                style: TextStyle(
                  fontSize: 13,
                  fontStyle: _liveTranscript.isEmpty ? FontStyle.italic : FontStyle.normal,
                  color: _liveTranscript.isNotEmpty
                      ? colors.textPrimary
                      : colors.textMuted,
                  height: 1.4,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.edit_note_rounded, size: 16),
                label: const Text('Edit Text', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.textPrimary,
                  side: BorderSide(color: colors.border),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _stopAndEditRecording,
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                icon: const Icon(Icons.arrow_upward_rounded, size: 15),
                label: const Text('Send Audio', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _stopAndSendRecording,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSynthesizingIndicator(AppColorPalette colors) {
    IconData stageIcon;
    Color stageColor;
    switch (_currentThinkingStage) {
      case 'retrieving':
        stageIcon = Icons.search_rounded;
        stageColor = colors.accent;
        break;
      case 'thinking':
        stageIcon = Icons.auto_awesome_outlined;
        stageColor = colors.accent;
        break;
      case 'generating':
        stageIcon = Icons.auto_awesome_outlined;
        stageColor = colors.success;
        break;
      default:
        stageIcon = Icons.sync_rounded;
        stageColor = colors.accent;
    }

    return FadeSlideIn(
      child: Container(
        margin: const EdgeInsets.only(right: 24, bottom: 20),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(20).copyWith(
            topLeft: const Radius.circular(4),
          ),
          border: Border.all(
            color: stageColor.withValues(alpha: 0.35),
            width: 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Stage Status Bar
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: stageColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(stageIcon, size: 14, color: stageColor),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _currentThinkingMessage.isNotEmpty
                        ? _currentThinkingMessage
                        : 'Thinking...',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _cancelGeneration,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  ),
                  child: Text('Stop', style: TextStyle(fontSize: 11, color: colors.danger, fontWeight: FontWeight.bold)),
                ),
              ],
            ),

            // Provider Reasoning disclosure
            if (_streamingReasoning.isNotEmpty) ...[
              const SizedBox(height: 10),
              InkWell(
                onTap: () {
                  setState(() {
                    _isReasoningExpanded = !_isReasoningExpanded;
                  });
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: colors.border,
                      width: 0.6,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.auto_awesome_outlined, size: 13, color: colors.accent),
                      const SizedBox(width: 6),
                      Text(
                        'Thinking Process',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: colors.accent,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        _isReasoningExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: colors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
              if (_isReasoningExpanded) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _streamingReasoning,
                    style: TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: colors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ],

            // Realtime streaming answer preview
            if (_streamingAnswer.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                _streamingAnswer,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.55,
                  color: colors.textPrimary,
                ),
              ),
            ] else ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                backgroundColor: colors.border,
                valueColor: AlwaysStoppedAnimation<Color>(stageColor),
                minHeight: 2,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildReasoningCard(String reasoning, AppColorPalette colors) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        leading: Icon(Icons.auto_awesome_outlined, size: 14, color: colors.accent),
        title: Text(
          'Thinking Process',
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: colors.accent,
            letterSpacing: 0.5,
          ),
        ),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: colors.border,
                width: 0.6,
              ),
            ),
            child: Text(
              reasoning,
              style: TextStyle(
                fontSize: 11,
                fontFamily: 'monospace',
                color: colors.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserBubble(_ChatMessage message, AppColorPalette colors) {
    final hasAudio = message.isAudio;
    final durSec = message.audioDurationSec ?? 0;
    final durStr = durSec > 0
        ? '${(durSec ~/ 60).toString().padLeft(2, '0')}:${(durSec % 60).toString().padLeft(2, '0')}'
        : 'Voice Memo';

    return FadeSlideIn(
      child: Align(
        alignment: Alignment.centerRight,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          margin: const EdgeInsets.only(left: 48, bottom: 20),
          decoration: BoxDecoration(
            color: colors.isDark ? colors.surfaceElevated : colors.accentMuted,
            borderRadius: BorderRadius.circular(18).copyWith(
              bottomRight: const Radius.circular(4),
            ),
            border: Border.all(
              color: colors.isDark ? colors.borderHighlight : colors.accent.withValues(alpha: 0.22),
              width: 0.8,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasAudio) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: colors.accentMuted,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.mic_rounded, size: 12, color: colors.accent),
                          const SizedBox(width: 4),
                          Text(
                            durStr,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: colors.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'AUDIO MEMO',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
              ],
              Text(
                message.text,
                style: TextStyle(
                  fontSize: 14,
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAiBubble(_ChatMessage message, AppColorPalette colors) {
    return FadeSlideIn(
      child: Align(
        alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.all(18),
        margin: const EdgeInsets.only(right: 24, bottom: 24),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(22).copyWith(
            topLeft: const Radius.circular(4),
          ),
          border: Border.all(
            color: colors.border,
            width: 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: colors.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: colors.success.withValues(alpha: 0.3),
                      width: 0.6,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.success,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'GROUNDED ANSWER',
                        style: TextStyle(
                          color: colors.success,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
                if (message.groundedAccuracy != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: colors.accentMuted,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      message.groundedAccuracy!,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        color: colors.accent,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                IconButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    _saveResponseAsNote(message.text, colors);
                  },
                  icon: const Icon(Icons.note_add_outlined, size: 15),
                  color: colors.textMuted,
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Save to Notes',
                ),
                IconButton(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: message.text));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Answer copied to clipboard'),
                        duration: Duration(milliseconds: 1200),
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  color: colors.textMuted,
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Copy Answer',
                ),
              ],
            ),
            if (message.reasoning != null && message.reasoning!.isNotEmpty) ...[
              const SizedBox(height: 8),
              _buildReasoningCard(message.reasoning!, colors),
            ],
            const SizedBox(height: 10),
            Text(
              message.text,
              style: TextStyle(
                fontSize: 14,
                height: 1.55,
                color: colors.textPrimary,
              ),
            ),
            if (message.toolCalls != null && message.toolCalls!.isNotEmpty) ...[
              const SizedBox(height: 14),
              for (final tool in message.toolCalls!)
                _buildExecutedActionCard(tool, message.createdNoteId, colors),
            ],
            const SizedBox(height: 12),
            _buildResponseActionRow(message.text, colors),
            if (message.sources != null && message.sources!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'GROUNDED SOURCES (${message.sources!.length})',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: colors.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: message.sources!.map((s) {
                  return _buildSourcePill(
                    title: s.title,
                    tag: s.tag,
                    colors: colors,
                    onTap: () {
                      if (s.noteId != null) {
                        widget.onSourceNoteTap?.call(s.noteId!);
                        final notes = ref.read(notesProvider);
                        final match = notes.where((n) => n.id == s.noteId).firstOrNull;
                        if (match != null) {
                          Navigator.push(
                            context,
                            EditorialPageRoute(
                              builder: (context) => NoteEditorScreen(
                                noteId: match.id,
                                initialTitle: match.title,
                                initialContent: match.content,
                                tag: match.tag,
                                tagColor: match.tagColor,
                                initialImagePaths: match.imagePaths,
                                initialAudioPath: match.audioPath,
                              ),
                            ),
                          );
                          return;
                        }
                      }
                      Navigator.push(
                        context,
                        EditorialPageRoute(
                          builder: (context) => const NoteEditorScreen(),
                        ),
                      );
                    },
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

  Widget _buildExecutedActionCard(Map<String, dynamic> tool, String? createdNoteId, AppColorPalette colors) {
    final toolName = tool['tool']?.toString() ?? 'action';
    final message = tool['message']?.toString() ?? 'Action executed';
    final params = tool['parameters'] is Map ? tool['parameters'] as Map : {};
    final title = params['title']?.toString() ?? params['name']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.success.withValues(alpha: colors.isDark ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colors.success.withValues(alpha: 0.3),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: colors.success.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.check_rounded, size: 14, color: colors.success),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                if (title.isNotEmpty)
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          if (toolName == 'create_note')
            TextButton(
              onPressed: () {
                final notes = ref.read(notesProvider);
                final match = createdNoteId != null
                    ? notes.where((n) => n.id == createdNoteId).firstOrNull
                    : notes.firstOrNull;
                if (match != null) {
                  Navigator.push(
                    context,
                    EditorialPageRoute(
                      builder: (context) => NoteEditorScreen(
                        noteId: match.id,
                        initialTitle: match.title,
                        initialContent: match.content,
                        tag: match.tag,
                        tagColor: match.tagColor,
                        initialImagePaths: match.imagePaths,
                        initialAudioPath: match.audioPath,
                      ),
                    ),
                  );
                } else {
                  Navigator.push(
                    context,
                    EditorialPageRoute(
                      builder: (context) => const NoteEditorScreen(),
                    ),
                  );
                }
              },
              style: TextButton.styleFrom(
                foregroundColor: colors.accent,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: const Text('Open Note', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }

  void _saveResponseAsNote(String text, AppColorPalette colors) {
    final words = text.split(' ');
    final title = words.length > 5 ? '${words.take(5).join(' ')}...' : 'Saved Note';
    final note = NoteModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      content: text,
      snippet: text.length > 80 ? '${text.substring(0, 80)}...' : text,
      date: 'Just now',
      category: 'Ideas',
      tag: 'NOTE',
      tagColor: colors.accent,
      icon: Icons.sticky_note_2_rounded,
    );
    ref.read(notesProvider.notifier).addNote(note);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Saved response as a new note!')),
    );
  }

  Widget _buildResponseActionRow(String text, AppColorPalette colors) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildActionPill(
            icon: Icons.note_add_outlined,
            label: 'Save as Note',
            colors: colors,
            onTap: () => _saveResponseAsNote(text, colors),
          ),
          const SizedBox(width: 8),
          _buildActionPill(
            icon: Icons.checklist_rounded,
            label: 'Extract Tasks',
            colors: colors,
            onTap: () {
              final lines = text
                  .split('\n')
                  .map((l) => l.replaceAll(RegExp(r'^[-*•\d.]\s*'), '').trim())
                  .where((l) => l.length > 5)
                  .take(4)
                  .toList();
              if (lines.isNotEmpty) {
                ref.read(tasksProvider.notifier).addExtractedTasks(
                  lines,
                  project: 'Ask Notes',
                  sourceNote: 'Ask Notes Actions',
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Created ${lines.length} task(s)!')),
                );
              }
            },
          ),
          const SizedBox(width: 8),
          _buildActionPill(
            icon: Icons.copy_rounded,
            label: 'Copy',
            colors: colors,
            onTap: () {
              Clipboard.setData(ClipboardData(text: text));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Copied to clipboard')),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActionPill({
    required IconData icon,
    required String label,
    required AppColorPalette colors,
    required VoidCallback onTap,
  }) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: colors.surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: colors.border,
            width: 0.6,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: colors.textSecondary),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSourcePill({
    required String title,
    required String tag,
    required AppColorPalette colors,
    required VoidCallback onTap,
  }) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: colors.surfaceElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: colors.border,
            width: 0.6,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.link_rounded, size: 13, color: colors.accent),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              tag,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: colors.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
