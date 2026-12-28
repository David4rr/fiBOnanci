import 'package:flutter/material.dart';

/// Returns [Duration.zero] when system reduced-motion is enabled.
Duration healthAnimDuration(BuildContext context, Duration normal) =>
    (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ? Duration.zero : normal;

/// Staggered, finite fade-and-rise reveal without AnimationController boilerplate.
class HealthEntranceReveal extends StatelessWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;

  const HealthEntranceReveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 420),
    this.offsetY = 12.0,
  });

  @override
  Widget build(BuildContext context) {
    final total = healthAnimDuration(context, delay + duration);
    if (total == Duration.zero) return child;
    final start = (delay.inMilliseconds / total.inMilliseconds).clamp(0.0, 0.95);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: total,
      curve: Interval(start, 1.0, curve: Curves.easeOutCubic),
      child: child,
      builder: (_, t, c) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, offsetY * (1.0 - t)),
          child: c,
        ),
      ),
    );
  }
}

/// Shared animated horizontal progress bar for Financial Health Audit.
class HealthAnimatedBar extends StatelessWidget {
  final double ratio;
  final double height;
  final Color trackColor;
  final Color fillColor;
  final double? borderRadius;
  final double minVisibleRatio;
  final Duration duration;

  const HealthAnimatedBar({
    super.key,
    required this.ratio,
    required this.height,
    required this.trackColor,
    required this.fillColor,
    this.borderRadius,
    this.minVisibleRatio = 0.06,
    this.duration = const Duration(milliseconds: 600),
  });

  @override
  Widget build(BuildContext context) {
    final clamped = ratio.isFinite ? ratio.clamp(0.0, 1.0) : 0.0;
    final target = clamped > 0 ? clamped.clamp(minVisibleRatio, 1.0) : 0.0;
    final radius = BorderRadius.circular(borderRadius ?? (height / 2));

    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.0, end: target),
          duration: healthAnimDuration(context, duration),
          curve: Curves.easeOutCubic,
          builder: (_, animatedWidth, _) => Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: trackColor),
              if (animatedWidth > 0.001)
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: animatedWidth.clamp(0.0, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: fillColor, borderRadius: radius),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
