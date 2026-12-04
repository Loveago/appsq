import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/skeleton_loader.dart';
import '../../../../core/models/note_model.dart';
import '../../../../core/models/smart_list_model.dart';
import '../../../../core/providers/app_state_providers.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/ocr_service.dart';

class AiExtractSheet extends ConsumerStatefulWidget {
  final String rawThought;
  final String? imagePath;
  final SmartScanResult? scanResult;
  final VoidCallback? onApply;

  const AiExtractSheet({
    super.key,
    this.rawThought = 'Meeting discussion and deliverables note.',
    this.imagePath,
    this.scanResult,
    this.onApply,
  });

  @override
  ConsumerState<AiExtractSheet> createState() => _AiExtractSheetState();
}

class _AiExtractSheetState extends ConsumerState<AiExtractSheet> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  String _documentType = 'GENERAL_NOTE';
  String _suggestedTitle = 'Scanned Document';
  String _summary = '';
  double _confidenceScore = 0.95;

  // Recipe specific states
  bool _isRecipe = false;
  List<Map<String, dynamic>> _ingredients = [];
  List<String> _shoppingList = [];
  List<Map<String, dynamic>> _prepTasks = [];
  List<Map<String, dynamic>> _cookingTasks = [];
  List<Map<String, dynamic>> _detectedRecipes = [];
  int _selectedRecipeIndex = 0;

  // General Actionable Tasks
  List<Map<String, dynamic>> _actionableTasks = [];
  List<bool> _checkedTasks = [];

  // Uncertain Items for review
  List<Map<String, dynamic>> _uncertainItems = [];

  // Active Tab for Recipes
  late TabController _tabController;

  final List<String> _availableDocTypes = [
    'GENERAL_NOTE',
    'RECIPE',
    'COOKBOOK',
    'SHOPPING_LIST',
    'MEETING_NOTES',
    'STUDY_NOTES',
    'PROJECT_PLAN',
    'RECEIPT_EXPENSES',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _performExtraction();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _performExtraction() async {
    final text = widget.rawThought.trim();
    if (text.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final hint = {
        'ocrConfidence': widget.scanResult?.confidenceScore ?? 0.9,
        'detectedType': widget.scanResult?.documentType ?? 'GENERAL',
        'isHandwritten': widget.scanResult?.isHandwritten ?? false,
      };

      final res = await ApiClient.instance.extractSmartDocument(text, imageHint: hint);

      if (mounted) {
        setState(() {
          _documentType = res['documentType']?.toString() ?? 'GENERAL_NOTE';
          _suggestedTitle = res['title']?.toString() ?? 'Scanned Document';
          _summary = res['summary']?.toString() ?? '';
          _confidenceScore = (res['confidenceScore'] is num) ? (res['confidenceScore'] as num).toDouble() : 0.9;
          _isRecipe = res['isRecipe'] == true || _documentType == 'RECIPE' || _documentType == 'COOKBOOK';

          _ingredients = (res['ingredients'] as List<dynamic>?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];
          _shoppingList = (res['shoppingListItems'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
          _prepTasks = (res['prepTasks'] as List<dynamic>?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];
          _cookingTasks = (res['cookingTasks'] as List<dynamic>?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];
          _detectedRecipes = (res['detectedRecipes'] as List<dynamic>?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];

          final rawTasks = (res['actionableTasks'] as List<dynamic>?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];
          _actionableTasks = rawTasks.isNotEmpty ? rawTasks : [
            {
              'title': 'Review and verify extracted document',
              'priority': 'MEDIUM',
              'isExplicitCommitment': true,
              'category': 'GENERAL',
            }
          ];
          _checkedTasks = List.filled(_actionableTasks.length, true);

          _uncertainItems = (res['uncertainItems'] as List<dynamic>?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];

          // Also check OCR uncertain words
          if (widget.scanResult != null && widget.scanResult!.uncertainWords.isNotEmpty && _uncertainItems.isEmpty) {
            for (final word in widget.scanResult!.uncertainWords.take(4)) {
              _uncertainItems.add({
                'originalSnippet': word,
                'bestGuess': word,
                'field': 'OCR Handwriting',
                'reason': 'Low confidence handwritten word. Please verify.',
              });
            }
          }

          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _documentType = widget.scanResult?.documentType ?? 'GENERAL_NOTE';
          _suggestedTitle = 'Scanned Document';
          _actionableTasks = [
            {'title': 'Review captured document', 'priority': 'MEDIUM', 'isExplicitCommitment': true}
          ];
          _checkedTasks = [true];
          _isLoading = false;
        });
      }
    }
  }

  void _commitToSecondBrain() {
    final selectedTasks = <String>[];
    final selectedTaskObjects = <Map<String, dynamic>>[];
    for (int i = 0; i < _actionableTasks.length; i++) {
      if (i < _checkedTasks.length && _checkedTasks[i]) {
        final t = _actionableTasks[i];
        selectedTaskObjects.add(t);
        selectedTasks.add(t['title']?.toString() ?? 'Action item');
      }
    }

    try {
      // 1. Create Note in notesProvider
      final note = NoteModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: _suggestedTitle,
        content: widget.rawThought,
        snippet: _isRecipe
            ? 'Recipe with ${_ingredients.length} ingredients & ${_prepTasks.length + _cookingTasks.length} steps'
            : (selectedTasks.isNotEmpty ? '${selectedTasks.length} task(s): ${selectedTasks.first}' : widget.rawThought),
        date: 'Just now',
        category: _isRecipe ? 'Cooking' : 'Ideas',
        tag: widget.imagePath != null ? 'SCAN' : 'NOTE',
        tagColor: _isRecipe ? AppColors.amber : (widget.imagePath != null ? AppColors.emerald : AppColors.primary),
        icon: _isRecipe ? Icons.restaurant_menu_rounded : (widget.imagePath != null ? Icons.document_scanner_rounded : Icons.auto_awesome_rounded),
        extractedTasks: selectedTasks,
        imagePaths: widget.imagePath != null ? [widget.imagePath!] : const [],
      );
      ref.read(notesProvider.notifier).addNote(note);

      // 2. If Shopping List exists, create a SmartListModel
      if (_shoppingList.isNotEmpty) {
        final smartList = SmartListModel(
          id: 'list_${DateTime.now().millisecondsSinceEpoch}',
          title: 'Shopping List: $_suggestedTitle',
          isAiGenerated: true,
          items: _shoppingList.map((item) => SmartListItemModel(
            id: 'item_${item.hashCode}_${DateTime.now().millisecondsSinceEpoch}',
            content: item,
            isCompleted: false,
          )).toList(),
        );
        ref.read(smartListsProvider.notifier).addList(smartList);
      }

      // 3. Add committed tasks to tasksProvider (deduplicating against existing)
      if (selectedTaskObjects.isNotEmpty) {
        ref.read(tasksProvider.notifier).addExtractedTasks(
          selectedTaskObjects,
          project: _isRecipe ? 'Kitchen & Recipe' : 'General',
          sourceNote: _suggestedTitle,
        );
      }

      // 4. Also add preparation and cooking tasks if user has recipe
      if (_isRecipe) {
        final recipeSteps = <String>[];
        for (final pt in _prepTasks) {
          recipeSteps.add('[Prep] ${pt['instruction']}');
        }
        for (final ct in _cookingTasks) {
          recipeSteps.add('[Cook] ${ct['instruction']}');
        }
        if (recipeSteps.isNotEmpty) {
          ref.read(tasksProvider.notifier).addExtractedTasks(
            recipeSteps,
            project: 'Cooking: $_suggestedTitle',
            sourceNote: _suggestedTitle,
          );
        }
      }
    } catch (_) {}

    if (widget.onApply != null) {
      widget.onApply!();
    } else {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isRecipe
              ? 'Saved Recipe! Created shopping list & tasks.'
              : 'Saved to workspace! ${selectedTasks.length} task(s) created.'),
          duration: const Duration(milliseconds: 2200),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return FadeSlideIn(
      child: Container(
        height: MediaQuery.of(context).size.height * 0.88,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(
            color: colors.borderHighlight,
            width: 0.8,
          ),
        ),
        child: SafeArea(
          child: Column(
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
              const SizedBox(height: 14),

              // Header bar with Doc Type Selector
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: colors.accentMuted,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      _isRecipe ? Icons.restaurant_menu_rounded : Icons.document_scanner_rounded,
                      color: colors.accent,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DOCUMENT EXTRACTION',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                            color: colors.textPrimary,
                          ),
                        ),
                        Text(
                          'Confidence: ${(_confidenceScore * 100).toInt()}% • Dynamic Classification',
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Document type badge / selector
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.accentMuted,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: colors.accent.withValues(alpha: 0.3)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _availableDocTypes.contains(_documentType) ? _documentType : 'GENERAL_NOTE',
                        isDense: true,
                        icon: Icon(Icons.arrow_drop_down, size: 16, color: colors.accent),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: colors.accent),
                        dropdownColor: colors.surface,
                        onChanged: (val) {
                          if (val != null) {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _documentType = val;
                              _isRecipe = val == 'RECIPE' || val == 'COOKBOOK';
                            });
                          }
                        },
                        items: _availableDocTypes.map((t) => DropdownMenuItem(
                          value: t,
                          child: Text(t.replaceAll('_', ' ')),
                        )).toList(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Title Header
              Text(
                _suggestedTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              if (_summary.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  _summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 10),

              // Main Body Content
              Expanded(
                child: _isLoading
                    ? const ShimmerListPlaceholder(
                        itemCount: 3,
                        padding: EdgeInsets.symmetric(vertical: 8),
                      )
                    : SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Cookbook multi-recipe selector if present
                            if (_detectedRecipes.length > 1) ...[
                              _buildCookbookSelector(colors),
                              const SizedBox(height: 14),
                            ],

                            // Uncertain Items Review Card (Flagged low-confidence handwriting)
                            if (_uncertainItems.isNotEmpty) ...[
                              _buildUncertainItemsCard(colors),
                              const SizedBox(height: 14),
                            ],

                            // Dedicated Recipe View vs General Task View
                            if (_isRecipe) ...[
                              _buildRecipeTabs(colors),
                              const SizedBox(height: 14),
                              _buildRecipeTabContent(colors),
                            ] else ...[
                              _buildActionableTasksCard(colors),
                            ],
                          ],
                        ),
                      ),
              ),

              const SizedBox(height: 12),

              // Commit Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _commitToSecondBrain,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(
                    _isRecipe
                        ? 'Save Recipe & Shopping List'
                        : 'Save (${_actionableTasks.where((t) => _checkedTasks.isNotEmpty && _checkedTasks[_actionableTasks.indexOf(t)]).length}) Tasks to Workspace',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCookbookSelector(AppColorPalette colors) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.warning.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.menu_book_rounded, color: colors.warning, size: 16),
              const SizedBox(width: 8),
              Text(
                'COOKBOOK DETECTED (${_detectedRecipes.length} RECIPES)',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: colors.warning),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Select which recipe you want to import into your personal recipe collection:',
            style: TextStyle(fontSize: 11),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: List.generate(_detectedRecipes.length, (i) {
              final r = _detectedRecipes[i];
              final isSel = i == _selectedRecipeIndex;
              return ChoiceChip(
                label: Text(r['title']?.toString() ?? 'Recipe ${i + 1}'),
                selected: isSel,
                onSelected: (val) {
                  if (val) {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedRecipeIndex = i);
                  }
                },
                selectedColor: colors.accent,
                labelStyle: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isSel ? Colors.white : colors.textPrimary,
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildUncertainItemsCard(AppColorPalette colors) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.danger.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: colors.danger, size: 16),
              const SizedBox(width: 8),
              Text(
                'UNCERTAIN HANDWRITING / ITEMS FLAGGED',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: colors.danger),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'The following text was ambiguous or smudged. Tap to confirm or edit:',
            style: TextStyle(fontSize: 11),
          ),
          const SizedBox(height: 8),
          for (final unc in _uncertainItems)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '“${unc['originalSnippet']}”',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Best guess: ${unc['bestGuess']} (${unc['reason']})',
                      style: TextStyle(fontSize: 11, color: colors.textMuted),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRecipeTabs(AppColorPalette colors) {
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: colors.accent,
          borderRadius: BorderRadius.circular(10),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: Colors.white,
        unselectedLabelColor: colors.textMuted,
        labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        tabs: [
          Tab(text: 'Ingredients (${_ingredients.length})'),
          Tab(text: 'Shopping (${_shoppingList.length})'),
          Tab(text: 'Prep & Cook (${_prepTasks.length + _cookingTasks.length})'),
        ],
      ),
    );
  }

  Widget _buildRecipeTabContent(AppColorPalette colors) {
    return AnimatedBuilder(
      animation: _tabController,
      builder: (context, _) {
        final index = _tabController.index;
        if (index == 0) {
          // Ingredients
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final ing in _ingredients)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.circle, size: 6, color: colors.warning),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ing['raw']?.toString() ?? '',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (ing['isOptional'] == true)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: colors.success.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text('Optional', style: TextStyle(fontSize: 9, color: colors.success)),
                        ),
                    ],
                  ),
                ),
            ],
          );
        } else if (index == 1) {
          // Shopping List
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final shop in _shoppingList)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.shopping_bag_outlined, size: 14, color: colors.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          shop,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        } else {
          // Prep & Cook tasks
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_prepTasks.isNotEmpty) ...[
                Text('PREPARATION PHASE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: colors.accent)),
                const SizedBox(height: 6),
                for (final pt in _prepTasks)
                  _buildRecipeStepItem(pt['stepNumber']?.toString() ?? '•', pt['instruction']?.toString() ?? '', 'Prep', colors),
                const SizedBox(height: 10),
              ],
              if (_cookingTasks.isNotEmpty) ...[
                Text('COOKING PHASE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: colors.warning)),
                const SizedBox(height: 6),
                for (final ct in _cookingTasks)
                  _buildRecipeStepItem(ct['stepNumber']?.toString() ?? '•', ct['instruction']?.toString() ?? '', 'Cook', colors),
              ],
            ],
          );
        }
      },
    );
  }

  Widget _buildRecipeStepItem(String num, String instruction, String phase, AppColorPalette colors) {
    final phaseColor = phase == 'Prep' ? colors.accent : colors.warning;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: phaseColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              num,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: phaseColor,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              instruction,
              style: const TextStyle(fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionableTasksCard(AppColorPalette colors) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.checklist_rounded, size: 16, color: colors.success),
              const SizedBox(width: 8),
              Text(
                'ACTIONABLE COMMITMENTS (${_actionableTasks.length} DETECTED)',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < _actionableTasks.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap: () {
                  HapticFeedback.lightImpact();
                  setState(() {
                    _checkedTasks[i] = !_checkedTasks[i];
                  });
                },
                borderRadius: BorderRadius.circular(8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      child: Icon(
                        _checkedTasks[i] ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                        key: ValueKey<bool>(_checkedTasks[i]),
                        size: 18,
                        color: _checkedTasks[i] ? colors.success : colors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _actionableTasks[i]['title']?.toString() ?? '',
                            style: TextStyle(
                              fontSize: 13,
                              decoration: _checkedTasks[i] ? TextDecoration.lineThrough : null,
                              color: _checkedTasks[i] ? colors.textMuted : colors.textPrimary,
                              fontWeight: _checkedTasks[i] ? FontWeight.normal : FontWeight.w600,
                            ),
                          ),
                          if (_actionableTasks[i]['category'] != null)
                            Text(
                              'Category: ${_actionableTasks[i]['category']} • Explicit Commitment',
                              style: TextStyle(fontSize: 10, color: colors.textMuted),
                            ),
                        ],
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
}
