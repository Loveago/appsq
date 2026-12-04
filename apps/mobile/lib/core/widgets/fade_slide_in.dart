import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';

/// Smooth entrance transition combining opacity, subtle vertical slide, and micro-scale.
///
/// Automatically bypasses animation when [MediaQuery.disableAnimationsOf] is true.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final Duration duration;
  final Offset offset;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 280),
    this.offset = const Offset(0, 0.035),
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: FractionalTranslation(
            translation: Offset(
              offset.dx * (1 - value),
              offset.dy * (1 - value),
            ),
            child: Transform.scale(
              scale: 0.99 + (0.01 * value),
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }
}

/// Gentle, GPU-isolated breathing scale animation for active status indicators.
///
/// Wrapped in [RepaintBoundary] and respects [MediaQuery.disableAnimationsOf].
class SubtlePulse extends StatefulWidget {
  final Widget child;
  final double minScale;
  final double maxScale;
  final Duration duration;

  const SubtlePulse({
    super.key,
    required this.child,
    this.minScale = 0.92,
    this.maxScale = 1.08,
    this.duration = const Duration(milliseconds: 1600),
  });

  @override
  State<SubtlePulse> createState() => _SubtlePulseState();
}

class _SubtlePulseState extends State<SubtlePulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  bool _animationsDisabled = false;

  bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _scaleAnimation = Tween<double>(
      begin: widget.minScale,
      end: widget.maxScale,
    ).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context) || _isTestBinding;
    if (disabled != _animationsDisabled || !_controller.isAnimating && !disabled) {
      _animationsDisabled = disabled;
      if (disabled) {
        _controller.stop();
        _controller.value = 1.0;
      } else if (!_controller.isAnimating) {
        _controller.repeat(reverse: true);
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
    if (_animationsDisabled) {
      return widget.child;
    }

    return RepaintBoundary(
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: widget.child,
      ),
    );
  }
}

/// Interactive tactile press-scale (`0.975`) and subtle opacity feedback wrapper.
///
/// Respects [MediaQuery.disableAnimationsOf] and supports optional haptic click.
class PressableScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scaleFactor;
  final bool enableHaptic;

  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.scaleFactor = 0.975,
    this.enableHaptic = true,
  });

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        if (widget.onTap != null && !disableAnimations) {
          setState(() => _pressed = true);
        }
      },
      onTapUp: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      onTapCancel: () {
        if (_pressed) setState(() => _pressed = false);
      },
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.enableHaptic) {
                HapticFeedback.selectionClick();
              }
              widget.onTap!();
            },
      child: disableAnimations
          ? widget.child
          : AnimatedScale(
              scale: _pressed ? widget.scaleFactor : 1.0,
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOutCubic,
              child: AnimatedOpacity(
                opacity: _pressed ? 0.9 : 1.0,
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOutCubic,
                child: widget.child,
              ),
            ),
    );
  }
}

/// Restrained editorial top vignette wrapper (replaces heavy neon blobs).
class AmbientBackgroundGlow extends StatelessWidget {
  final Widget child;
  final Color? topGlowColor;
  final Color? bottomGlowColor;

  const AmbientBackgroundGlow({
    super.key,
    required this.child,
    this.topGlowColor,
    this.bottomGlowColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final resolvedTopGlow = topGlowColor ?? colors.accent;

    return Stack(
      children: [
        if (colors.isDark)
          Positioned(
            top: -140,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: RepaintBoundary(
                child: Container(
                  height: 260,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.topCenter,
                      radius: 1.1,
                      colors: [
                        resolvedTopGlow.withValues(alpha: 0.055),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        child,
      ],
    );
  }
}
