import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/routing/editorial_page_route.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/models/note_model.dart';
import '../../../../core/providers/app_state_providers.dart';
import 'note_editor_screen.dart';
import '../../ads/presentation/ad_banner_widget.dart';

class NotesScreen extends StatelessWidget {
  final VoidCallback? onBack;

  const NotesScreen({super.key, this.onBack});

  @override
  Widget build(BuildContext context) {
    try {
      ProviderScope.containerOf(context, listen: false);
      return _NotesScreenView(onBack: onBack);
    } catch (_) {
      return ProviderScope(child: _NotesScreenView(onBack: onBack));
    }
  }
}

class _NotesScreenView extends ConsumerStatefulWidget {
  final VoidCallback? onBack;

  const _NotesScreenView({this.onBack});

  @override
  ConsumerState<_NotesScreenView> createState() => _NotesScreenViewState();
}

class _NotesScreenViewState extends ConsumerState<_NotesScreenView> {
  int _selectedCategoryIndex = 0; // 0: All, 1: Meetings, 2: Ideas, 3: Architecture, 4: Pinned
  String _sortMode = 'newest'; // 'newest', 'pinned', 'az'
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<NoteModel> _filterNotes(List<NoteModel> notes) {
    final query = _searchController.text.toLowerCase();
    final filtered = notes.where((note) {
      final matchesSearch = note.title.toLowerCase().contains(query) ||
          note.snippet.toLowerCase().contains(query) ||
          note.content.toLowerCase().contains(query);
      if (!matchesSearch) return false;

      if (_selectedCategoryIndex == 1) {
        return note.category.toLowerCase() == 'meetings';
      }
      if (_selectedCategoryIndex == 2) {
        return note.category.toLowerCase() == 'ideas';
      }
      if (_selectedCategoryIndex == 3) {
        return note.category.toLowerCase() == 'architecture';
      }
      if (_selectedCategoryIndex == 4) {
        return note.isPinned;
      }
      return true;
    }).toList();

    if (_sortMode == 'pinned') {
      filtered.sort((a, b) {
        if (a.isPinned == b.isPinned) return 0;
        return a.isPinned ? -1 : 1;
      });
    } else if (_sortMode == 'az') {
      filtered.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    }
    return filtered;
  }

  void _deleteWithUndo(NoteModel note) {
    try {
      ref.read(notesProvider.notifier).deleteNote(note.id);
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text('Deleted "${note.title}"'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              try {
                ref.read(notesProvider.notifier).addNote(note);
              } catch (_) {}
            },
          ),
        ),
      );
  }

  void _confirmDeleteNote(NoteModel note) {
    final colors = AppColors.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        title: const Text(
          'Delete Note?',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Are you sure you want to delete "${note.title}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              _deleteWithUndo(note);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final allNotes = ref.watch(notesProvider);
    final filteredNotes = _filterNotes(allNotes);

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
                    color: colors.surface,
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
                border: Border.all(
                  color: colors.borderHighlight,
                ),
              ),
              child: Icon(
                Icons.description_rounded,
                color: colors.textPrimary,
                size: 15,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Indexed Notes',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  '${allNotes.length} total • Synced',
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
          PopupMenuButton<String>(
            tooltip: 'Sort Notes',
            icon: Icon(Icons.sort_rounded, size: 20, color: colors.textSecondary),
            color: colors.surface,
            onSelected: (val) {
              HapticFeedback.selectionClick();
              setState(() => _sortMode = val);
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'newest',
                child: Text(
                  'Newest',
                  style: TextStyle(
                    fontWeight: _sortMode == 'newest' ? FontWeight.w700 : FontWeight.w400,
                    color: _sortMode == 'newest' ? colors.accent : colors.textPrimary,
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'pinned',
                child: Text(
                  'Pinned First',
                  style: TextStyle(
                    fontWeight: _sortMode == 'pinned' ? FontWeight.w700 : FontWeight.w400,
                    color: _sortMode == 'pinned' ? colors.accent : colors.textPrimary,
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'az',
                child: Text(
                  'A–Z',
                  style: TextStyle(
                    fontWeight: _sortMode == 'az' ? FontWeight.w700 : FontWeight.w400,
                    color: _sortMode == 'az' ? colors.accent : colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                EditorialPageRoute(
                  builder: (context) => NoteEditorScreen(
                    noteId: 'new',
                    initialTitle: 'Untitled Note',
                    initialContent: '',
                    tag: 'NEW',
                    tagColor: colors.accent,
                  ),
                ),
              );
            },
            icon: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: colors.textPrimary,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                Icons.add_rounded,
                color: colors.background,
                size: 16,
              ),
            ),
            tooltip: 'Create New Note',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Search Input
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13),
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
                    size: 16,
                    color: colors.textMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Search notes by content or concept...',
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: colors.textMuted,
                        ),
                        border: InputBorder.none,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  if (_searchController.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 16),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                    ),
                ],
              ),
            ),
          ),

          // Categories Bar
          Container(
            height: 38,
            margin: const EdgeInsets.fromLTRB(20, 6, 20, 10),
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              children: [
                _buildCategoryPill(0, 'All Notes', colors),
                _buildCategoryPill(4, 'Pinned', colors),
                _buildCategoryPill(1, '🎙️ Meetings', colors),
                _buildCategoryPill(2, '💡 Ideas', colors),
                _buildCategoryPill(3, '⚙️ Architecture', colors),
              ],
            ),
          ),

          // Notes List
          Expanded(
            child: filteredNotes.isEmpty
                ? Center(
                    child: Text(
                      'No notes found',
                      style: TextStyle(
                        color: colors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                    physics: const BouncingScrollPhysics(),
                    itemCount: filteredNotes.length + 1,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (index == filteredNotes.length) {
                        return const AdBannerWidget(
                          placement: 'notes_list',
                          margin: EdgeInsets.symmetric(vertical: 8),
                        );
                      }
                      final note = filteredNotes[index];
                      return _buildNoteCard(note, colors, index);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryPill(int index, String label, AppColorPalette colors) {
    final isSelected = _selectedCategoryIndex == index;
    return GestureDetector(
      onTap: () {
        if (_selectedCategoryIndex != index) {
          HapticFeedback.selectionClick();
          setState(() => _selectedCategoryIndex = index);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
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

  Widget _buildNoteCard(NoteModel note, AppColorPalette colors, int index) {
    final tagColor = note.tagColor;

    return FadeSlideIn(
      child: PressableScale(
        onTap: () {
          Navigator.push(
            context,
            EditorialPageRoute(
              builder: (context) => NoteEditorScreen(
                noteId: note.id,
                initialTitle: note.title,
                initialContent: note.content,
                tag: note.tag,
                tagColor: tagColor,
                initialImagePaths: note.imagePaths,
                initialAudioPath: note.audioPath,
              ),
            ),
          );
        },
        child: GestureDetector(
          onLongPress: () => _confirmDeleteNote(note),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: colors.border,
                width: 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: colors.border),
                  ),
                  child: Icon(note.icon, color: tagColor, size: 16),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: tagColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              note.tag,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                                color: tagColor,
                              ),
                            ),
                          ),
                          if (note.imagePaths.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surfaceElevated,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.image_outlined,
                                    size: 10,
                                    color: colors.textMuted,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${note.imagePaths.length}',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: colors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (note.audioPath != null &&
                              note.audioPath!.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: colors.accentMuted,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.mic_rounded,
                                    size: 10,
                                    color: colors.accent,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    'VOICE',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: colors.accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const Spacer(),
                          if (note.isPinned) ...[
                            Icon(
                              Icons.push_pin_rounded,
                              size: 12,
                              color: colors.accent,
                            ),
                            const SizedBox(width: 5),
                          ],
                          Text(
                            note.date,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Hero(
                        tag: 'note_title_${note.id}',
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
                          child: Text(
                            note.title,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        note.snippet,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 18,
                    color: colors.textMuted,
                  ),
                  onSelected: (val) {
                    if (val == 'pin') {
                      HapticFeedback.lightImpact();
                      try {
                        ref.read(notesProvider.notifier).togglePin(note.id);
                      } catch (_) {}
                    } else if (val == 'delete') {
                      _deleteWithUndo(note);
                    }
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem(
                      value: 'pin',
                      child: Row(
                        children: [
                          Icon(
                            note.isPinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
                            color: colors.textPrimary,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            note.isPinned ? 'Unpin Note' : 'Pin Note',
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            color: colors.danger,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Delete Note',
                            style: TextStyle(
                              color: colors.danger,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
