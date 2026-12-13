import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/skeleton_loader.dart';
import '../../../../core/models/note_model.dart';
import '../../../../core/providers/app_state_providers.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/widgets/audio_playback_bar.dart';
import '../../../../core/services/audio_service.dart';
import 'package:intl/intl.dart';
import 'ai_extract_sheet.dart';
import 'note_templates.dart';

class NoteEditorScreen extends StatelessWidget {
  final String noteId;
  final String initialTitle;
  final String initialContent;
  final String tag;
  final Color tagColor;
  final List<String> initialImagePaths;
  final String? initialAudioPath;

  const NoteEditorScreen({
    super.key,
    this.noteId = 'new',
    this.initialTitle = '',
    this.initialContent = '',
    this.tag = 'NOTE',
    this.tagColor = AppColors.primary,
    this.initialImagePaths = const [],
    this.initialAudioPath,
  });

  factory NoteEditorScreen.fromNote(NoteModel note) {
    return NoteEditorScreen(
      noteId: note.id,
      initialTitle: note.title,
      initialContent: note.content,
      tag: note.tag,
      tagColor: note.tagColor,
      initialImagePaths: note.imagePaths,
      initialAudioPath: note.audioPath,
    );
  }

  @override
  Widget build(BuildContext context) {
    try {
      ProviderScope.containerOf(context, listen: false);
      return _NoteEditorScreenView(
        noteId: noteId,
        initialTitle: initialTitle,
        initialContent: initialContent,
        tag: tag,
        tagColor: tagColor,
        initialImagePaths: initialImagePaths,
        initialAudioPath: initialAudioPath,
      );
    } catch (_) {
      return ProviderScope(
        child: _NoteEditorScreenView(
          noteId: noteId,
          initialTitle: initialTitle,
          initialContent: initialContent,
          tag: tag,
          tagColor: tagColor,
          initialImagePaths: initialImagePaths,
          initialAudioPath: initialAudioPath,
        ),
      );
    }
  }
}

class _NoteEditorScreenView extends ConsumerStatefulWidget {
  final String noteId;
  final String initialTitle;
  final String initialContent;
  final String tag;
  final Color tagColor;
  final List<String> initialImagePaths;
  final String? initialAudioPath;

  const _NoteEditorScreenView({
    required this.noteId,
    required this.initialTitle,
    required this.initialContent,
    required this.tag,
    required this.tagColor,
    this.initialImagePaths = const [],
    this.initialAudioPath,
  });

  @override
  ConsumerState<_NoteEditorScreenView> createState() => _NoteEditorScreenViewState();
}

class _NoteEditorScreenViewState extends ConsumerState<_NoteEditorScreenView> {
  late TextEditingController _titleController;
  late TextEditingController _contentController;
  final UndoHistoryController _undoController = UndoHistoryController();
  late List<String> _imagePaths;
  String? _audioPath;
  bool _isProcessingAi = false;
  String? _aiFeedbackMessage;

  // Authoritative Note Identity & Autosave State
  late String _currentNoteId;
  bool _isCreatedInState = false;
  Timer? _autosaveTimer;
  String _saveStatus = 'Saved'; // 'Saving...', 'Saved', 'Pending Sync', 'Failed to save'

  @override
  void initState() {
    super.initState();
    _currentNoteId = widget.noteId == 'new'
        ? 'note_${DateTime.now().millisecondsSinceEpoch}'
        : widget.noteId;
    _isCreatedInState = widget.noteId != 'new';

    _titleController = TextEditingController(text: widget.initialTitle);
    _contentController = TextEditingController(text: widget.initialContent);
    _imagePaths = List<String>.from(widget.initialImagePaths);
    _audioPath = widget.initialAudioPath;

    _titleController.addListener(_onTextChanged);
    _contentController.addListener(_onTextChanged);

    // If opening an existing note from store, ensure imagePaths and audioPath are populated
    if (widget.noteId != 'new') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          final notes = ref.read(notesProvider);
          final existing = notes.where((n) => n.id == widget.noteId).firstOrNull;
          if (existing != null && mounted) {
            setState(() {
              if (_imagePaths.isEmpty && existing.imagePaths.isNotEmpty) {
                _imagePaths = List<String>.from(existing.imagePaths);
              }
              if (_audioPath == null && existing.audioPath != null) {
                _audioPath = existing.audioPath;
              }
            });
          }
        } catch (_) {}
      });
    }

    // Ad suppression guardrail: strictly never show ads while typing / editing
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        ref.read(adSuppressionProvider.notifier).state = true;
      } catch (_) {}
    });
  }

  void _onTextChanged() {
    if (!mounted) return;
    if (_saveStatus != 'Saving...') {
      setState(() {
        _saveStatus = 'Saving...';
      });
    }
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) {
        _saveNote(isManual: false);
      }
    });
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    _titleController.removeListener(_onTextChanged);
    _contentController.removeListener(_onTextChanged);
    _titleController.dispose();
    _contentController.dispose();
    _undoController.dispose();
    super.dispose();
  }

  void _insertMarkdown(String prefix, {String suffix = '', bool atLineStart = false}) {
    HapticFeedback.selectionClick();
    final text = _contentController.text;
    final selection = _contentController.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;

    if (atLineStart) {
      final lineStart = start == 0 ? 0 : text.lastIndexOf('\n', start - 1) + 1;
      final updated = text.replaceRange(lineStart, lineStart, prefix);
      _contentController.value = TextEditingValue(
        text: updated,
        selection: TextSelection.collapsed(offset: start + prefix.length),
      );
      return;
    }

    final selected = text.substring(start, end);
    final replacement = '$prefix$selected$suffix';
    final updated = text.replaceRange(start, end, replacement);
    final newCursor = selected.isEmpty ? start + prefix.length : start + replacement.length;
    _contentController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: newCursor),
    );
  }

  Future<void> _exportMarkdown() async {
    final title = _titleController.text.trim().isEmpty
        ? 'Untitled Note'
        : _titleController.text.trim();
    final body = _contentController.text.trim();
    final dateStr = DateFormat('MMM d, yyyy').format(DateTime.now());
    final md = '# $title\n\n**Tag:** ${widget.tag} | **Date:** $dateStr\n\n$body\n';
    try {
      final box = context.findRenderObject() as RenderBox?;
      await Share.share(
        md,
        subject: '$title.md',
        sharePositionOrigin: box != null ? box.localToGlobal(Offset.zero) & box.size : null,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not export Markdown: $e')),
        );
      }
    }
  }

  void _showTemplatesSheet() {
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
                'APPLY TEMPLATE',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: colors.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              for (final tpl in templates)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.article_outlined, color: colors.accent),
                  title: Text(tpl.title, style: TextStyle(fontWeight: FontWeight.w600, color: colors.textPrimary)),
                  subtitle: Text(tpl.subtitle, style: TextStyle(fontSize: 12, color: colors.textSecondary)),
                  onTap: () {
                    Navigator.pop(ctx);
                    if (_titleController.text.trim().isEmpty) {
                      _titleController.text = tpl.defaultTitle;
                    }
                    if (_contentController.text.trim().isEmpty) {
                      _contentController.text = tpl.body;
                    } else {
                      _contentController.text = '${_contentController.text.trim()}\n\n${tpl.body}';
                    }
                    _saveNote();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _wordAndReadTimeLabel() {
    final trimmed = _contentController.text.trim();
    if (trimmed.isEmpty) return '0 words · 0 min read';
    final words = trimmed.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final mins = (words / 200).ceil().clamp(1, 999);
    return '$words ${words == 1 ? 'word' : 'words'} · $mins min read';
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, imageQuality: 85);
      if (picked != null) {
        setState(() {
          _imagePaths.add(picked.path);
        });
        _saveNote();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not access image: $e')),
        );
      }
    }
  }

  void _removeImage(int index) {
    if (index >= 0 && index < _imagePaths.length) {
      setState(() {
        _imagePaths.removeAt(index);
      });
      _saveNote();
    }
  }

  void _recordVoiceNote() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _NoteVoiceRecorderSheet(
        onAudioRecorded: (path, transcript) {
          setState(() {
            _audioPath = path;
            if (_contentController.text.trim().isEmpty) {
              _contentController.text = transcript;
            } else if (transcript.isNotEmpty && !_contentController.text.contains(transcript)) {
              _contentController.text = '${_contentController.text.trim()}\n\n$transcript';
            }
          });
          _saveNote();
        },
      ),
    );
  }

  void _saveNote({bool isManual = false}) {
    _autosaveTimer?.cancel();
    final title = _titleController.text.trim().isEmpty ? 'Untitled Note' : _titleController.text.trim();
    final content = _contentController.text;
    final snippet = content.length > 80 ? '${content.substring(0, 80)}...' : content;

    try {
      final notes = ref.read(notesProvider);
      final existingIndex = notes.indexWhere((n) => n.id == _currentNoteId);

      if (existingIndex >= 0 || _isCreatedInState) {
        // UPDATE existing note with the SAME persistent ID
        final target = existingIndex >= 0 ? notes[existingIndex] : notes.where((n) => n.id == _currentNoteId).firstOrNull;
        final updated = (target ?? NoteModel(
          id: _currentNoteId,
          title: title,
          content: content,
          snippet: snippet,
          date: 'Just now',
          category: 'Ideas',
          tag: widget.tag,
          tagColor: widget.tagColor,
          icon: NoteModel.iconForCategory('Ideas'),
        )).copyWith(
          title: title,
          content: content,
          snippet: snippet,
          imagePaths: _imagePaths,
          audioPath: _audioPath,
        );
        ref.read(notesProvider.notifier).updateNote(updated);
      } else {
        // CREATE note ONCE with authoritative _currentNoteId
        final newNote = NoteModel(
          id: _currentNoteId,
          title: title,
          content: content,
          snippet: snippet,
          date: 'Just now',
          category: 'Ideas',
          tag: widget.tag,
          tagColor: widget.tagColor,
          icon: NoteModel.iconForCategory('Ideas'),
          imagePaths: _imagePaths,
          audioPath: _audioPath,
        );
        ref.read(notesProvider.notifier).addNote(newNote);
        _isCreatedInState = true;
      }

      if (mounted) {
        setState(() {
          _saveStatus = 'Saved';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saveStatus = 'Pending Sync';
        });
      }
    }
  }

  void _confirmDeleteNote() {
    final colors = AppColors.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        title: const Text(
          'Delete Note?',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'This note will be permanently removed from your workspace.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: TextStyle(color: colors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(ctx).pop(); // Dismiss dialog
              try {
                ref.read(notesProvider.notifier).deleteNote(_currentNoteId);
              } catch (_) {}
              if (mounted) {
                Navigator.of(context).pop(); // Exit editor
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _openSetReminderDialog() {
    _saveNote();
    final colors = AppColors.of(context);
    final noteTitle = _titleController.text.trim().isNotEmpty
        ? _titleController.text.trim()
        : 'Review Note';
    final reminderTitleController = TextEditingController(text: 'Review: $noteTitle');
    DateTime selectedDateTime = DateTime.now().add(const Duration(hours: 2));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Set Note Reminder',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => Navigator.of(modalCtx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reminderTitleController,
                  decoration: InputDecoration(
                    labelText: 'Reminder Title',
                    filled: true,
                    fillColor: colors.surfaceElevated,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today_rounded, size: 14),
                        label: Text(DateFormat('MMM d').format(selectedDateTime)),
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
                        icon: const Icon(Icons.access_time_rounded, size: 14),
                        label: Text(DateFormat('h:mm a').format(selectedDateTime)),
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
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () async {
                      await ref.read(remindersProvider.notifier).addReminder(
                            title: reminderTitleController.text.trim(),
                            remindAt: selectedDateTime,
                            noteId: _currentNoteId,
                          );
                      if (modalCtx.mounted) {
                        Navigator.of(modalCtx).pop();
                      }
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Reminder scheduled for this note')),
                        );
                      }
                    },
                    child: const Text('Schedule Reminder', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _triggerAiAction(String action) async {
    if (action == 'extract') {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => AiExtractSheet(
          rawThought: _contentController.text,
          imagePath: _imagePaths.isNotEmpty ? _imagePaths.first : null,
        ),
      );
      return;
    }

    setState(() {
      _isProcessingAi = true;
      _aiFeedbackMessage = 'Running $action...';
    });

    if (action == 'summarize') {
      final summary = await ApiClient.instance.summarizeNote(_contentController.text);
      if (!mounted) return;
      setState(() {
        _isProcessingAi = false;
        _aiFeedbackMessage = summary;
      });
      return;
    }

    if (action == 'extract_tasks_direct') {
      try {
        final res = await ApiClient.instance.extractContext(_contentController.text);
        final tasksRaw = (res['tasks'] as List<dynamic>?) ?? [];
        final deadlines = (res['deadlines'] as List<dynamic>?) ?? [];
        if (tasksRaw.isNotEmpty) {
          final noteTitle = _titleController.text.trim();
          ref.read(tasksProvider.notifier).addExtractedTasks(
            tasksRaw,
            project: noteTitle.isNotEmpty ? noteTitle : 'Note Tasks',
            sourceNote: noteTitle.isNotEmpty ? noteTitle : 'Untitled Note',
          );
          final deadlineNote = deadlines.isNotEmpty
              ? ' Deadlines detected: ${deadlines.join(', ')}.'
              : '';
          if (!mounted) return;
          setState(() {
            _isProcessingAi = false;
            _aiFeedbackMessage = 'Added ${tasksRaw.length} task(s) to your Tasks board.$deadlineNote';
          });
          return;
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _isProcessingAi = false;
        _aiFeedbackMessage = 'No specific action items detected in this note.';
      });
      return;
    }

    if (action == 'rewrite' || action == 'professional' || action == 'checklist' || action == 'email') {
      final style = action == 'professional' ? 'executive' : action;
      final rewritten = await ApiClient.instance.rewriteNote(_contentController.text, style: style);
      if (!mounted) return;
      setState(() {
        _contentController.text = rewritten;
        _saveNote();
        _isProcessingAi = false;
        _aiFeedbackMessage = action == 'checklist'
            ? 'Action checklist generated from note.'
            : (action == 'email'
                ? 'Drafted executive email from note.'
                : 'Note polished with improved clarity.');
      });
      return;
    }

    if (action == 'ask') {
      try {
        final notes = ref.read(notesProvider);
        final res = await ApiClient.instance.askNotes('Analyze and provide key takeaways: ${_contentController.text}', notes);
        final ans = res['answer']?.toString() ?? 'Note analyzed with key takeaways identified.';
        if (!mounted) return;
        setState(() {
          _isProcessingAi = false;
          _aiFeedbackMessage = ans;
        });
        return;
      } catch (_) {}
    }

    if (action == 'context') {
      try {
        final res = await ApiClient.instance.extractContext(_contentController.text);
        final people = (res['people'] as List<dynamic>?)?.join(', ') ?? '';
        final projects = (res['projects'] as List<dynamic>?)?.join(', ') ?? '';
        final deadlines = (res['deadlines'] as List<dynamic>?)?.join(', ') ?? '';
        final taskCount = (res['tasks'] as List<dynamic>?)?.length ?? 0;
        final parts = <String>[
          if (people.isNotEmpty) 'People: $people',
          if (projects.isNotEmpty) 'Topics: $projects',
          if (deadlines.isNotEmpty) 'Deadlines: $deadlines',
          if (taskCount > 0) '$taskCount action(s)',
        ];
        if (!mounted) return;
        setState(() {
          _isProcessingAi = false;
          _aiFeedbackMessage = parts.isNotEmpty
              ? parts.join(' • ')
              : 'No named people, projects, or deadlines detected yet.';
        });
        return;
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _isProcessingAi = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return PopScope(
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          _saveNote();
          try {
            ref.read(adSuppressionProvider.notifier).state = false;
          } catch (_) {}
        }
      },
      child: Scaffold(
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
            onPressed: () {
              _saveNote();
              try {
                ref.read(adSuppressionProvider.notifier).state = false;
              } catch (_) {}
              Navigator.maybePop(context);
            },
          ),
          title: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: widget.tagColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              widget.tag,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: widget.tagColor,
              ),
            ),
          ),
          actions: [
            // Undo / Redo
            ValueListenableBuilder<UndoHistoryValue>(
              valueListenable: _undoController,
              builder: (context, value, _) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Undo',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.undo_rounded,
                        size: 19,
                        color: value.canUndo ? colors.textPrimary : colors.textMuted.withValues(alpha: 0.4),
                      ),
                      onPressed: value.canUndo ? () => _undoController.undo() : null,
                    ),
                    IconButton(
                      tooltip: 'Redo',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.redo_rounded,
                        size: 19,
                        color: value.canRedo ? colors.textPrimary : colors.textMuted.withValues(alpha: 0.4),
                      ),
                      onPressed: value.canRedo ? () => _undoController.redo() : null,
                    ),
                  ],
                );
              },
            ),
            // More Menu (Templates, Export Markdown, Reminder, Delete)
            PopupMenuButton<String>(
              tooltip: 'More options',
              icon: Icon(Icons.more_horiz_rounded, size: 20, color: colors.textSecondary),
              color: colors.surface,
              onSelected: (val) {
                if (val == 'templates') {
                  _showTemplatesSheet();
                } else if (val == 'export_md') {
                  _exportMarkdown();
                } else if (val == 'reminder') {
                  _openSetReminderDialog();
                } else if (val == 'delete') {
                  _confirmDeleteNote();
                }
              },
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: 'templates',
                  child: Row(
                    children: [
                      Icon(Icons.dashboard_customize_outlined, size: 17, color: colors.textPrimary),
                      const SizedBox(width: 8),
                      Text('Templates', style: TextStyle(color: colors.textPrimary, fontSize: 13)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'export_md',
                  child: Row(
                    children: [
                      Icon(Icons.ios_share_rounded, size: 17, color: colors.textPrimary),
                      const SizedBox(width: 8),
                      Text('Export as Markdown (.md)', style: TextStyle(color: colors.textPrimary, fontSize: 13)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'reminder',
                  child: Row(
                    children: [
                      Icon(Icons.alarm_add_rounded, size: 17, color: colors.textPrimary),
                      const SizedBox(width: 8),
                      Text('Set Reminder', style: TextStyle(color: colors.textPrimary, fontSize: 13)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline_rounded, size: 17, color: colors.danger),
                      const SizedBox(width: 8),
                      Text('Delete Note', style: TextStyle(color: colors.danger, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
            // Save & Status Button
            IconButton(
              onPressed: () {
                _saveNote(isManual: true);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Note changes saved.'),
                    duration: Duration(seconds: 1),
                  ),
                );
              },
              icon: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _saveStatus == 'Saving...'
                      ? colors.accent.withValues(alpha: 0.7)
                      : (_saveStatus == 'Pending Sync' ? colors.warning : colors.accent),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_saveStatus == 'Saving...')
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    else if (_saveStatus == 'Pending Sync')
                      const Icon(Icons.cloud_queue_rounded, size: 14, color: Colors.white)
                    else
                      const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                    const SizedBox(width: 5),
                    Text(
                      _saveStatus,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Column(
          children: [
            // AI Feedback Banner (if active)
            if (_aiFeedbackMessage != null)
              FadeSlideIn(
                offset: const Offset(0, -0.05),
                child: Container(
                  margin: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: colors.accentMuted,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colors.accent.withValues(alpha: 0.3),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded, color: colors.accent, size: 16),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _aiFeedbackMessage!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 14),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => _aiFeedbackMessage = null),
                      ),
                    ],
                  ),
                ),
              ),

            // Note Editor Area
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title Input
                    Hero(
                      tag: 'note_title_${widget.noteId}',
                      flightShuttleBuilder: (
                        flightContext,
                        animation,
                        flightDirection,
                        fromHeroContext,
                        toHeroContext,
                      ) {
                        return Material(
                          type: MaterialType.transparency,
                          child: DefaultTextStyle.merge(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            child: toHeroContext.widget,
                          ),
                        );
                      },
                      child: Material(
                        type: MaterialType.transparency,
                        child: TextField(
                          controller: _titleController,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                            letterSpacing: -0.4,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Note Title...',
                            hintStyle: TextStyle(
                              color: colors.textMuted,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _contentController,
                      builder: (context, _, __) {
                        return Text(
                          _wordAndReadTimeLabel(),
                          style: AppTheme.monoStyle(
                            context,
                            fontSize: 11,
                            color: colors.textMuted,
                          ),
                        );
                      },
                    ),
                    // Images Gallery Strip
                    if (_imagePaths.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 94,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: _imagePaths.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 10),
                          itemBuilder: (context, index) {
                            final path = _imagePaths[index];
                            final file = File(path);
                            final exists = file.existsSync();
                            return Stack(
                              children: [
                                Container(
                                  width: 94,
                                  height: 94,
                                  decoration: BoxDecoration(
                                    color: colors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: colors.border,
                                      width: 0.8,
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: exists
                                      ? Image.file(
                                          file,
                                          fit: BoxFit.cover,
                                        )
                                      : Center(
                                          child: Icon(
                                            Icons.image_rounded,
                                            size: 28,
                                            color: colors.textMuted,
                                          ),
                                        ),
                                ),
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: GestureDetector(
                                    onTap: () => _removeImage(index),
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],

                    // Voice Note Player (if note has recorded audio)
                    if (_audioPath != null && _audioPath!.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      AudioPlaybackBar(
                        audioPath: _audioPath!,
                        title: 'Attached Audio Note',
                        onRemove: () {
                          setState(() {
                            _audioPath = null;
                          });
                          _saveNote();
                        },
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Quick Media Attachment Affordance (Camera & Gallery)
                    Row(
                      children: [
                        InkWell(
                          onTap: () => _pickImage(ImageSource.gallery),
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
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.photo_library_outlined, size: 14, color: colors.textSecondary),
                                const SizedBox(width: 6),
                                Text(
                                  'Add Image',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => _pickImage(ImageSource.camera),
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
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.camera_alt_outlined, size: 14, color: colors.textSecondary),
                                const SizedBox(width: 6),
                                Text(
                                  'Take Photo',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_audioPath == null || _audioPath!.isEmpty) ...[
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: _recordVoiceNote,
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: colors.surfaceElevated,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: colors.accent.withValues(alpha: 0.4),
                                  width: 0.6,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.mic_rounded, size: 14, color: colors.accent),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Add Voice',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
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

                    const SizedBox(height: 16),

                    // Content Input
                    TextField(
                      controller: _contentController,
                      undoController: _undoController,
                      maxLines: null,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.6,
                        color: colors.textSecondary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Start writing your thought, meeting note or project detail...',
                        hintStyle: TextStyle(
                          color: colors.textMuted,
                          fontSize: 14.5,
                        ),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Quick Markdown Formatting Strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                border: Border(
                  top: BorderSide(color: colors.border, width: 0.8),
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFormatChip('H1', () => _insertMarkdown('# ', atLineStart: true), colors),
                    _buildFormatChip('Bold', () => _insertMarkdown('**', suffix: '**'), colors),
                    _buildFormatChip('Bullet', () => _insertMarkdown('- ', atLineStart: true), colors),
                    _buildFormatChip('Checklist', () => _insertMarkdown('- [ ] ', atLineStart: true), colors),
                    _buildFormatChip('Code', () => _insertMarkdown('`', suffix: '`'), colors),
                  ],
                ),
              ),
            ),

            // Note Tools Toolbar at bottom
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(
                  top: BorderSide(
                    color: colors.border,
                    width: 0.8,
                  ),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded, size: 14, color: colors.accent),
                      const SizedBox(width: 6),
                      Text(
                        'NOTE TOOLS',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: colors.textMuted,
                        ),
                      ),
                      if (_isProcessingAi) ...[
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(strokeWidth: 1.5, color: colors.accent),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildAiToolPill(
                          icon: Icons.checklist_rounded,
                          label: 'Extract Tasks',
                          accent: colors.success,
                          colors: colors,
                          onTap: () => _triggerAiAction('extract'),
                        ),
                        _buildAiToolPill(
                          icon: Icons.add_task_rounded,
                          label: 'Quick Tasks Board',
                          accent: colors.success,
                          colors: colors,
                          onTap: () => _triggerAiAction('extract_tasks_direct'),
                        ),
                        _buildAiToolPill(
                          icon: Icons.summarize_rounded,
                          label: 'Summarize',
                          accent: colors.accent,
                          colors: colors,
                          onTap: () => _triggerAiAction('summarize'),
                        ),
                        _buildAiToolPill(
                          icon: Icons.hub_rounded,
                          label: 'Find Context',
                          accent: colors.accent,
                          colors: colors,
                          onTap: () => _triggerAiAction('context'),
                        ),
                        _buildAiToolPill(
                          icon: Icons.auto_fix_high_rounded,
                          label: 'Rewrite',
                          accent: colors.warning,
                          colors: colors,
                          onTap: () => _triggerAiAction('rewrite'),
                        ),
                        _buildAiToolPill(
                          icon: Icons.military_tech_rounded,
                          label: 'Make Professional',
                          accent: AppColors.sky,
                          colors: colors,
                          onTap: () => _triggerAiAction('professional'),
                        ),
                        _buildAiToolPill(
                          icon: Icons.format_list_bulleted_rounded,
                          label: 'Create Checklist',
                          accent: colors.success,
                          colors: colors,
                          onTap: () => _triggerAiAction('checklist'),
                        ),
                        _buildAiToolPill(
                          icon: Icons.email_rounded,
                          label: 'Create Email',
                          accent: AppColors.terracotta,
                          colors: colors,
                          onTap: () => _triggerAiAction('email'),
                        ),
                        _buildAiToolPill(
                          icon: Icons.question_answer_rounded,
                          label: 'Ask AI',
                          accent: colors.danger,
                          colors: colors,
                          onTap: () => _triggerAiAction('ask'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFormatChip(String label, VoidCallback onTap, AppColorPalette colors) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.border, width: 0.8),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAiToolPill({
    required IconData icon,
    required String label,
    required Color accent,
    required AppColorPalette colors,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      child: PressableScale(
        onTap: _isProcessingAi ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(
              color: accent.withValues(alpha: colors.isDark ? 0.35 : 0.25),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: accent),
              const SizedBox(width: 6),
              Text(
                label,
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
    );
  }
}

class _NoteVoiceRecorderSheet extends StatefulWidget {
  final void Function(String audioPath, String transcript) onAudioRecorded;

  const _NoteVoiceRecorderSheet({required this.onAudioRecorded});

  @override
  State<_NoteVoiceRecorderSheet> createState() => _NoteVoiceRecorderSheetState();
}

class _NoteVoiceRecorderSheetState extends State<_NoteVoiceRecorderSheet> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  bool _isRecording = true;
  String _liveText = '';

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    AudioRecordingService.instance.startRecording(
      onWords: (words) {
        if (mounted && words.isNotEmpty) {
          setState(() => _liveText = words);
        }
      },
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    AudioRecordingService.instance.stopRecording();
    super.dispose();
  }

  Future<void> _stopAndFinish() async {
    HapticFeedback.mediumImpact();
    setState(() {
      _isRecording = false;
    });

    final RecordingResult? result = await AudioRecordingService.instance.stopRecording();
    final audioPath = result?.filePath;
    String finalTranscript = _liveText;

    if (audioPath != null && audioPath.isNotEmpty) {
      try {
        final res = await ApiClient.instance.transcribeAudio(
          audioPath,
          transcriptText: _liveText.isNotEmpty ? _liveText : null,
        );
        if (res['transcript'] != null && res['transcript'].toString().isNotEmpty) {
          finalTranscript = res['transcript'].toString();
        }
      } catch (_) {}
    }

    if (mounted) {
      Navigator.pop(context);
      widget.onAudioRecorded(audioPath ?? '', finalTranscript);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 34),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: colors.border,
          width: 0.8,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: colors.borderHighlight,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.mic_rounded, size: 18, color: colors.accent),
                  const SizedBox(width: 8),
                  Text(
                    'Record Audio Note',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: Icon(Icons.close_rounded, size: 18, color: colors.textSecondary),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_isRecording) ...[
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  final scale = 1.0 + (_pulseController.value * 0.15);
                  return Transform.scale(
                    scale: scale,
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.accent.withValues(alpha: 0.15 + (_pulseController.value * 0.1)),
                        border: Border.all(
                          color: colors.accent.withValues(alpha: 0.5),
                          width: 2,
                        ),
                      ),
                      child: Icon(Icons.mic_rounded, size: 34, color: colors.accent),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _liveText.isNotEmpty ? '"$_liveText"' : 'Listening... Speak your thought',
              style: TextStyle(
                fontSize: 13,
                fontStyle: FontStyle.italic,
                color: colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _stopAndFinish,
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.danger,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.stop_rounded, size: 16, color: Colors.white),
                  SizedBox(width: 6),
                  Text('Stop & Attach Audio', style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
                ],
              ),
            ),
          ] else ...[
            const SkeletonBox(width: 180, height: 14, borderRadius: 6),
            const SizedBox(height: 10),
            const SkeletonBox(width: 130, height: 12, borderRadius: 6),
            const SizedBox(height: 14),
            Text(
              'Transcribing audio...',
              style: TextStyle(fontSize: 12, color: colors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

