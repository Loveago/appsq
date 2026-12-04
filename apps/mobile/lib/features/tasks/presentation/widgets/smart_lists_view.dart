import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/providers/app_state_providers.dart';
import '../../../../core/widgets/editorial_badge.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/skeleton_loader.dart';

class SmartListsView extends ConsumerStatefulWidget {
  const SmartListsView({super.key});

  @override
  ConsumerState<SmartListsView> createState() => _SmartListsViewState();
}

class _SmartListsViewState extends ConsumerState<SmartListsView> {
  final TextEditingController _aiPromptController = TextEditingController();
  final TextEditingController _addItemController = TextEditingController();
  bool _isGenerating = false;

  @override
  void dispose() {
    _aiPromptController.dispose();
    _addItemController.dispose();
    super.dispose();
  }

  void _triggerAiListGeneration(String prompt) {
    if (prompt.trim().isEmpty) return;

    setState(() => _isGenerating = true);

    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;

      final input = prompt.trim();
      List<String> items = [];
      String title = input;

      if (input.toLowerCase().contains('office') || input.toLowerCase().contains('shopping')) {
        title = 'Office Setup Checklist';
        items = [
          'Ergonomic Monitor Arm',
          'USB-C Docking Station 100W',
          'Noise Canceling Headphones',
          'Surge Protector Power Strip',
          'Desk Mat & Wrist Rest',
        ];
      } else if (input.toLowerCase().contains('pack') || input.toLowerCase().contains('trip')) {
        title = 'Conference Trip Packing';
        items = [
          'Passport & Flight Confirmation',
          'Laptop & MagSafe Charger',
          'Universal Power Adapter',
          'Business Cards',
          'Casual & Business Attire',
        ];
      } else {
        title = 'AI Curated: $input';
        items = [
          'Core Deliverable 1',
          'Review specifications with stakeholders',
          'Draft implementation milestones',
          'Verify edge cases and fallback rules',
        ];
      }

      ref.read(smartListsProvider.notifier).generateAiList(title, items);
      _aiPromptController.clear();
      setState(() => _isGenerating = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final smartLists = ref.watch(smartListsProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
      physics: const BouncingScrollPhysics(),
      children: [
        // Natural Language List Creator Bar
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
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
                  Icon(Icons.auto_awesome_outlined, size: 14, color: colors.accent),
                  const SizedBox(width: 6),
                  Text(
                    'SMART LIST GENERATOR',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _aiPromptController,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'e.g. "Create a shopping list for my new office"',
                        hintStyle: TextStyle(
                          fontSize: 12,
                          color: colors.textMuted,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                      onSubmitted: _triggerAiListGeneration,
                    ),
                  ),
                  const SizedBox(width: 6),
                  ElevatedButton(
                    onPressed: _isGenerating ? null : () => _triggerAiListGeneration(_aiPromptController.text),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.accent,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: _isGenerating
                        ? const SkeletonBox(width: 44, height: 12, borderRadius: 4)
                        : const Text(
                            'Generate',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        if (_isGenerating) ...[
          const ShimmerListPlaceholder(
            itemCount: 1,
            padding: EdgeInsets.only(bottom: 14),
          ),
        ],

        if (smartLists.isEmpty && !_isGenerating)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No smart lists yet. Use the prompt above to generate your first checklist.',
                style: TextStyle(
                  fontSize: 12,
                  color: colors.textMuted,
                ),
              ),
            ),
          ),

        // Lists Rendering
        for (final list in smartLists) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colors.border,
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // List Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: colors.accentMuted,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(Icons.format_list_bulleted_rounded, size: 14, color: colors.accent),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          list.title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      if (list.isAiGenerated)
                        const EditorialBadge(
                          label: 'Curated',
                          icon: Icons.auto_awesome_outlined,
                          compact: true,
                        ),
                    ],
                  ),
                ),
                Divider(height: 1, color: colors.border),
                // Checklist Items
                for (final item in list.items)
                  PressableScale(
                    enableHaptic: false,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      ref.read(smartListsProvider.notifier).toggleItem(list.id, item.id);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Row(
                        children: [
                          Icon(
                            item.isCompleted ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                            size: 18,
                            color: item.isCompleted ? colors.success : colors.textMuted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.content,
                              style: TextStyle(
                                fontSize: 13,
                                color: item.isCompleted
                                    ? colors.textMuted
                                    : colors.textPrimary,
                                decoration: item.isCompleted ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                // Quick Add Item
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Add an item to ${list.title}...',
                            hintStyle: TextStyle(
                              fontSize: 11.5,
                              color: colors.textMuted,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          onSubmitted: (val) {
                            if (val.trim().isNotEmpty) {
                              ref.read(smartListsProvider.notifier).addItem(list.id, val.trim());
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
