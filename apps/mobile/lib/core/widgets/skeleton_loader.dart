import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Alias for [SkeletonBox] matching the rebrand spec terminology.
typedef ShimmerBlock = SkeletonBox;

/// Theme-aware skeleton placeholder with a smooth, GPU-isolated shimmer sweep.
///
/// Automatically disables animation when [MediaQuery.disableAnimationsOf] is true
/// or when running under a widget test binding.
class SkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final double borderRadius;
  final EdgeInsetsGeometry? margin;

  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = 8,
    this.margin,
  });

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _animationsDisabled = false;

  bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context) || _isTestBinding;
    if (disabled != _animationsDisabled ||
        (!_controller.isAnimating && !disabled)) {
      _animationsDisabled = disabled;
      if (disabled) {
        _controller.stop();
        _controller.value = 0.5;
      } else if (!_controller.isAnimating) {
        _controller.repeat();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final baseColor =
        isDark ? const Color(0xFF191B20) : const Color(0xFFEDEBE6);
    final highlightColor =
        isDark ? const Color(0xFF23262E) : const Color(0xFFF7F6F2);

    if (_animationsDisabled) {
      return Container(
        width: widget.width,
        height: widget.height,
        margin: widget.margin,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      );
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final slide = (_controller.value * 2) - 1;
          return Container(
            width: widget.width,
            height: widget.height,
            margin: widget.margin,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              gradient: LinearGradient(
                begin: Alignment(-1.0 + slide, -0.2),
                end: Alignment(1.0 + slide, 0.2),
                colors: [
                  baseColor,
                  highlightColor,
                  baseColor,
                ],
                stops: const [0.1, 0.5, 0.9],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Layout-accurate skeleton list placeholder for Notes, Reminders, Notifications, and Settings.
class ShimmerListPlaceholder extends StatelessWidget {
  final int itemCount;
  final EdgeInsetsGeometry padding;
  final double itemSpacing;

  const ShimmerListPlaceholder({
    super.key,
    this.itemCount = 4,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    this.itemSpacing = 12,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return ListView.separated(
      padding: padding,
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: itemCount,
      separatorBuilder: (_, __) => SizedBox(height: itemSpacing),
      itemBuilder: (context, index) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: SkeletonBox(
                      height: 16,
                      width: index.isEven ? 180 : 220,
                      borderRadius: 6,
                    ),
                  ),
                  const SizedBox(width: 16),
                  const SkeletonBox(
                    width: 54,
                    height: 20,
                    borderRadius: 99,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const SkeletonBox(height: 12, borderRadius: 6),
              const SizedBox(height: 8),
              const SkeletonBox(width: 210, height: 12, borderRadius: 6),
              const SizedBox(height: 14),
              const Row(
                children: [
                  SkeletonBox(width: 68, height: 10, borderRadius: 4),
                  SizedBox(width: 12),
                  SkeletonBox(width: 48, height: 10, borderRadius: 4),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
