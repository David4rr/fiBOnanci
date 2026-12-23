import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';

/// Lightweight 120Hz-safe progressive blur overlay behind the system status bar.
///
/// Renders zero [BackdropFilter] layers when [blurEffectsEnabledNotifier] is `false`,
/// when `topPadding <= 0`, or when [stepListenable] reports step `0` (at top of scroll).
/// Uses at most 2 tight clipped bands backed by pre-allocated [ImageFilter] instances
/// so scrolling allocates zero filter objects and stays within the 8.33ms 120Hz frame budget.
class ProgressiveStatusBarBlur extends StatelessWidget {
  static const int maxStep = 8;

  static const double _topMaxSigma = 6.5;
  static const double _bottomMaxSigma = 2.2;
  static const double _minActiveSigma = 0.5;

  static final List<ImageFilter?> _topFilters = List<ImageFilter?>.generate(
    maxStep + 1,
    (step) {
      if (step <= 0) return null;
      final sigma = _topMaxSigma * (step / maxStep);
      return sigma < _minActiveSigma ? null : ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp);
    },
    growable: false,
  );

  static final List<ImageFilter?> _bottomFilters = List<ImageFilter?>.generate(
    maxStep + 1,
    (step) {
      if (step <= 0) return null;
      final sigma = _bottomMaxSigma * (step / maxStep);
      return sigma < _minActiveSigma ? null : ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp);
    },
    growable: false,
  );

  final double extraFadeHeight;
  final ValueNotifier<bool>? enabledNotifier;
  final ValueListenable<int>? stepListenable;
  final int fixedStep;
  final bool allowZeroTopPadding;

  const ProgressiveStatusBarBlur({
    super.key,
    this.extraFadeHeight = 18.0,
    this.enabledNotifier,
    this.stepListenable,
    this.fixedStep = maxStep,
    this.allowZeroTopPadding = false,
  });

  /// Quantizes a vertical scroll offset (in logical pixels) to `0..maxStep`.
  static int stepForScrollOffset(double pixels, {double rampDistance = 28.0}) {
    if (!pixels.isFinite || pixels <= 0.5 || rampDistance <= 0) return 0;
    final normalized = (pixels / rampDistance).clamp(0.0, 1.0);
    return (normalized * maxStep).round().clamp(1, maxStep);
  }

  @override
  Widget build(BuildContext context) {
    final notifier = enabledNotifier ?? blurEffectsEnabledNotifier;
    return ValueListenableBuilder<bool>(
      valueListenable: notifier,
      builder: (context, enabled, _) {
        if (!enabled) return const SizedBox.shrink();
        final topPadding = MediaQuery.paddingOf(context).top;
        if (topPadding <= 0 && !allowZeroTopPadding) return const SizedBox.shrink();
        if (topPadding + extraFadeHeight <= 0) return const SizedBox.shrink();

        final listenable = stepListenable;
        if (listenable == null) {
          return _buildOverlay(topPadding, fixedStep.clamp(0, maxStep));
        }
        return ValueListenableBuilder<int>(
          valueListenable: listenable,
          builder: (context, rawStep, _) => _buildOverlay(topPadding, rawStep.clamp(0, maxStep)),
        );
      },
    );
  }

  Widget _buildOverlay(double topPadding, int step) {
    final topFilter = _topFilters[step];
    if (step <= 0 || topFilter == null) return const SizedBox.shrink();

    final bottomFilter = _bottomFilters[step];
    final progress = step / maxStep;
    final totalHeight = topPadding + extraFadeHeight;
    final isDark = AppColors.isDark;
    final baseColor = AppColors.canvasBg;

    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          key: const Key('progressive_status_bar_blur'),
          height: totalHeight,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Column(
                children: [
                  Expanded(
                    flex: 72,
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: topFilter,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 28,
                    child: bottomFilter == null
                        ? const SizedBox.shrink()
                        : ClipRect(
                            child: BackdropFilter(
                              filter: bottomFilter,
                              child: const SizedBox.expand(),
                            ),
                          ),
                  ),
                ],
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.48, 0.74, 1.0],
                    colors: [
                      baseColor.withValues(alpha: (isDark ? 0.90 : 0.92) * progress),
                      baseColor.withValues(alpha: (isDark ? 0.72 : 0.76) * progress),
                      baseColor.withValues(alpha: (isDark ? 0.36 : 0.40) * progress),
                      baseColor.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
