import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';

/// Transparent multi-band progressive blur overlay behind the system status bar.
/// Renders zero [BackdropFilter] layers when [blurEffectsEnabledNotifier] is `false`.
class ProgressiveStatusBarBlur extends StatelessWidget {
  final double extraFadeHeight;
  final ValueNotifier<bool>? enabledNotifier;

  const ProgressiveStatusBarBlur({
    super.key,
    this.extraFadeHeight = 22.0,
    this.enabledNotifier,
  });

  static const List<({int flex, double sigma})> _bands = [
    (flex: 30, sigma: 10.0),
    (flex: 25, sigma: 6.5),
    (flex: 23, sigma: 3.5),
    (flex: 22, sigma: 1.4),
  ];

  @override
  Widget build(BuildContext context) {
    final notifier = enabledNotifier ?? blurEffectsEnabledNotifier;
    return ValueListenableBuilder<bool>(
      valueListenable: notifier,
      builder: (context, enabled, _) {
        if (!enabled) return const SizedBox.shrink();
        final topPadding = MediaQuery.paddingOf(context).top;
        if (topPadding <= 0) return const SizedBox.shrink();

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
                      for (final band in _bands)
                        Expanded(
                          flex: band.flex,
                          child: ClipRect(
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: band.sigma, sigmaY: band.sigma),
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
                        stops: const [0.0, 0.58, 1.0],
                        colors: [
                          baseColor.withValues(alpha: isDark ? 0.62 : 0.68),
                          baseColor.withValues(alpha: isDark ? 0.28 : 0.30),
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
      },
    );
  }
}
