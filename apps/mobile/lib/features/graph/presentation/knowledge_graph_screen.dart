import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/providers/app_state_providers.dart';
import '../../../../core/models/note_model.dart';
import '../../../../core/models/task_model.dart';
import '../../../../core/routing/editorial_page_route.dart';
import '../../../../core/widgets/editorial_badge.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../notes/presentation/note_editor_screen.dart';

class GraphNode {
  final String id;
  final String label;
  final String type; // 'person', 'project', 'note', 'task', 'topic'
  final Color color;
  final Offset position;
  final String? noteId;

  const GraphNode({
    required this.id,
    required this.label,
    required this.type,
    required this.color,
    required this.position,
    this.noteId,
  });
}

class GraphEdge {
  final String fromId;
  final String toId;
  final String relationship;

  const GraphEdge({
    required this.fromId,
    required this.toId,
    required this.relationship,
  });
}

class KnowledgeGraphScreen extends ConsumerStatefulWidget {
  final VoidCallback? onBack;

  const KnowledgeGraphScreen({super.key, this.onBack});

  @override
  ConsumerState<KnowledgeGraphScreen> createState() => _KnowledgeGraphScreenState();
}

class _KnowledgeGraphScreenState extends ConsumerState<KnowledgeGraphScreen> {
  GraphNode? _selectedNode;
  String _selectedFilter = 'all'; // 'all', 'person', 'project', 'note', 'task'
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final TransformationController _transformController = TransformationController();

  @override
  void dispose() {
    _searchController.dispose();
    _transformController.dispose();
    super.dispose();
  }

  ({List<GraphNode> nodes, List<GraphEdge> edges}) _buildGraphData(
    List<NoteModel> notes,
    List<TaskModel> tasks,
    AppColorPalette colors,
  ) {
    if (notes.isEmpty && tasks.isEmpty) {
      return (
        nodes: const <GraphNode>[],
        edges: const <GraphEdge>[],
      );
    }

    final nodes = <GraphNode>[];
    final edges = <GraphEdge>[];
    final positions = [
      const Offset(180, 80),
      const Offset(180, 180),
      const Offset(70, 290),
      const Offset(290, 290),
      const Offset(60, 400),
      const Offset(300, 400),
      const Offset(180, 340),
      const Offset(120, 230),
      const Offset(240, 230),
    ];

    int posIndex = 0;
    for (int i = 0; i < notes.length && i < 5; i++) {
      final note = notes[i];
      final pos = positions[posIndex % positions.length];
      posIndex++;
      nodes.add(
        GraphNode(
          id: 'note_${note.id}',
          label: note.title.length > 20 ? '${note.title.substring(0, 17)}...' : note.title,
          type: 'note',
          color: note.tagColor,
          position: pos,
          noteId: note.id,
        ),
      );
    }

    for (int i = 0; i < tasks.length && i < 4; i++) {
      final task = tasks[i];
      final pos = positions[posIndex % positions.length];
      posIndex++;
      nodes.add(
        GraphNode(
          id: 'task_${task.id}',
          label: task.title.length > 20 ? '${task.title.substring(0, 17)}...' : task.title,
          type: 'task',
          color: task.isCompleted ? colors.success : colors.warning,
          position: pos,
        ),
      );
    }

    for (int i = 0; i < nodes.length - 1; i++) {
      edges.add(
        GraphEdge(
          fromId: nodes[i].id,
          toId: nodes[i + 1].id,
          relationship: i.isEven ? 'relates' : 'references',
        ),
      );
    }

    return (nodes: nodes, edges: edges);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final notes = ref.watch(notesProvider);
    final tasks = ref.watch(tasksProvider);
    final graphData = _buildGraphData(notes, tasks, colors);
    final currentNodes = graphData.nodes;
    final currentEdges = graphData.edges;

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
          onPressed: () {
            if (widget.onBack != null) {
              widget.onBack!();
            } else {
              Navigator.maybePop(context);
            }
          },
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
              child: Icon(Icons.hub_outlined, color: colors.accent, size: 16),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Knowledge Graph',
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
                  '${currentNodes.length} items • ${currentEdges.length} connected notes',
                  style: TextStyle(
                    fontSize: 10,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              _transformController.value = Matrix4.identity();
            },
            icon: Icon(Icons.center_focus_strong_outlined, size: 18, color: colors.textSecondary),
            tooltip: 'Reset View',
          ),
          IconButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Updated note connections.')),
              );
            },
            icon: Icon(Icons.refresh_rounded, size: 18, color: colors.textSecondary),
            tooltip: 'Refresh Connections',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          // Search Bar & Filter Chips at Top
          Positioned(
            top: 8,
            left: 20,
            right: 20,
            child: Column(
              children: [
                Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.border, width: 0.8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, size: 15, color: colors.textMuted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          style: TextStyle(fontSize: 12.5, color: colors.textPrimary),
                          decoration: InputDecoration(
                            hintText: 'Search nodes...',
                            hintStyle: TextStyle(fontSize: 12, color: colors.textMuted),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          onChanged: (val) => setState(() => _searchQuery = val),
                        ),
                      ),
                      if (_searchQuery.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          child: Icon(Icons.close_rounded, size: 15, color: colors.textMuted),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 32,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    children: [
                      _buildFilterPill('all', 'All Nodes', colors),
                      _buildFilterPill('person', 'People', colors),
                      _buildFilterPill('project', 'Projects', colors),
                      _buildFilterPill('task', 'Tasks', colors),
                      _buildFilterPill('note', 'Notes', colors),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Interactive 2D Canvas Area
          Positioned.fill(
            top: 94,
            bottom: _selectedNode != null ? 170 : 20,
            child: InteractiveViewer(
              transformationController: _transformController,
              minScale: 0.6,
              maxScale: 2.5,
              boundaryMargin: const EdgeInsets.all(100),
              child: GestureDetector(
                onTapUp: (details) {
                  final tapPos = details.localPosition;
                  GraphNode? tapped;
                  for (final node in currentNodes) {
                    final dist = (node.position - tapPos).distance;
                    if (dist < 40) {
                      tapped = node;
                      break;
                    }
                  }
                  if (tapped != null) {
                    HapticFeedback.selectionClick();
                  }
                  setState(() => _selectedNode = tapped);
                },
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _GraphPainter(
                      nodes: currentNodes,
                      edges: currentEdges,
                      selectedNode: _selectedNode,
                      filter: _selectedFilter,
                      searchQuery: _searchQuery,
                      colors: colors,
                    ),
                    child: Container(),
                  ),
                ),
              ),
            ),
          ),

          // Selected Node Details Card
          if (_selectedNode != null)
            Positioned(
              left: 20,
              right: 20,
              bottom: 24,
              child: FadeSlideIn(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _selectedNode!.color.withValues(alpha: 0.45),
                      width: 1.0,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: _selectedNode!.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(Icons.hub_outlined, color: _selectedNode!.color, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _selectedNode!.label,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Type: ${_selectedNode!.type.toUpperCase()} • Connected notes',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: colors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_selectedNode!.noteId != null)
                            ElevatedButton(
                              onPressed: () {
                                final notes = ref.read(notesProvider);
                                final matchedNote = notes.where((n) => n.id == _selectedNode!.noteId).firstOrNull;
                                Navigator.push(
                                  context,
                                  EditorialPageRoute(
                                    builder: (context) => NoteEditorScreen(
                                      noteId: _selectedNode!.noteId!,
                                      initialTitle: matchedNote?.title ?? _selectedNode!.label,
                                      initialContent: matchedNote?.content ?? 'Connected note in your workspace.',
                                      tag: matchedNote?.tag ?? 'NOTE',
                                      tagColor: matchedNote?.tagColor ?? colors.accent,
                                      initialImagePaths: matchedNote?.imagePaths ?? const [],
                                      initialAudioPath: matchedNote?.audioPath,
                                    ),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: colors.accent,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: Size.zero,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              child: const Text('Open Note', style: TextStyle(fontSize: 11, color: Colors.white)),
                            ),
                        ],
                      ),
                      Builder(
                        builder: (context) {
                          final neighborIds = <String>{
                            for (final e in currentEdges)
                              if (e.fromId == _selectedNode!.id)
                                e.toId
                              else if (e.toId == _selectedNode!.id)
                                e.fromId,
                          };
                          final neighbors = currentNodes.where((n) => neighborIds.contains(n.id)).toList();
                          if (neighbors.isEmpty) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: neighbors
                                  .map(
                                    (neighbor) => ActionChip(
                                      label: Text(
                                        neighbor.label,
                                        style: TextStyle(fontSize: 10.5, color: colors.textPrimary),
                                      ),
                                      backgroundColor: colors.surfaceElevated,
                                      side: BorderSide(color: colors.border),
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _selectedNode = neighbor);
                                      },
                                    ),
                                  )
                                  .toList(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterPill(String filterKey, String label, AppColorPalette colors) {
    final isSelected = _selectedFilter == filterKey;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedFilter = filterKey);
      },
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? colors.surfaceElevated : Colors.transparent,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: isSelected ? colors.accent : colors.border,
            width: 0.8,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? colors.accent : colors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _GraphPainter extends CustomPainter {
  final List<GraphNode> nodes;
  final List<GraphEdge> edges;
  final GraphNode? selectedNode;
  final String filter;
  final String searchQuery;
  final AppColorPalette colors;

  _GraphPainter({
    required this.nodes,
    required this.edges,
    required this.selectedNode,
    required this.filter,
    required this.searchQuery,
    required this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final edgePaint = Paint()
      ..color = colors.borderHighlight
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final activeEdgePaint = Paint()
      ..color = colors.accent
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;

    final nodeMap = {for (final n in nodes) n.id: n};

    // Draw Edges
    for (final edge in edges) {
      final from = nodeMap[edge.fromId];
      final to = nodeMap[edge.toId];
      if (from == null || to == null) continue;

      final isEdgeActive = selectedNode != null && (selectedNode!.id == from.id || selectedNode!.id == to.id);
      canvas.drawLine(from.position, to.position, isEdgeActive ? activeEdgePaint : edgePaint);
    }

    // Draw Nodes
    final q = searchQuery.trim().toLowerCase();
    for (final node in nodes) {
      final matchesFilter = filter == 'all' || node.type == filter;
      final matchesSearch = q.isEmpty || node.label.toLowerCase().contains(q);
      final isFilteredOut = !matchesFilter || !matchesSearch;
      final isSelected = selectedNode?.id == node.id;

      final nodePaint = Paint()
        ..color = isFilteredOut
            ? node.color.withValues(alpha: 0.2)
            : node.color.withValues(alpha: isSelected ? 1.0 : 0.85)
        ..style = PaintingStyle.fill;

      if (isSelected) {
        final selectionRingPaint = Paint()
          ..color = node.color.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
        canvas.drawCircle(node.position, 22, selectionRingPaint);
      }

      canvas.drawCircle(node.position, isSelected ? 18 : 14, nodePaint);

      // Node text label
      final textSpan = TextSpan(
        text: node.label,
        style: TextStyle(
          color: isFilteredOut ? colors.textMuted : colors.textPrimary,
          fontSize: 10.5,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        ),
      );
      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      )..layout();

      textPainter.paint(
        canvas,
        Offset(node.position.dx - (textPainter.width / 2), node.position.dy + 20),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GraphPainter oldDelegate) {
    return oldDelegate.selectedNode != selectedNode ||
        oldDelegate.filter != filter ||
        oldDelegate.searchQuery != searchQuery ||
        oldDelegate.colors != colors;
  }
}
