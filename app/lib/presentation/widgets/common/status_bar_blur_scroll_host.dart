import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import 'progressive_status_bar_blur.dart';

/// Exposes the top clearance height (status bar + floating header) to descendant
/// scroll views hosted inside [StatusBarBlurScrollHost].
class FloatingTopBarInset extends InheritedWidget {
  final double topInset;

  const FloatingTopBarInset({
    super.key,
    required this.topInset,
    required super.child,
  });

  static double topOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<FloatingTopBarInset>()?.topInset ?? 0.0;
  }

  @override
  bool updateShouldNotify(covariant FloatingTopBarInset oldWidget) =>
      (oldWidget.topInset - topInset).abs() > 0.5;
}

/// Hosts an edge-to-edge vertical scrollable view and toggles [ProgressiveStatusBarBlur]
/// on and off smoothly as the user scrolls, without rebuilding the scrollable child.
///
/// When [floatingHeader] is provided, the header floats transparently above scrolled content
/// under the status bar when blur is active, and paints a solid [AppColors.canvasBg] backing
/// when blur effects are disabled so scrolled text never collides with header controls.
class StatusBarBlurScrollHost extends StatefulWidget {
  final Widget child;
  final Widget? floatingHeader;
  final double estimatedHeaderHeight;
  final double extraBlurFadeHeight;
  final double rampDistance;
  final Object? resetKey;
  final ValueNotifier<bool>? enabledNotifier;
  final bool allowZeroTopPadding;

  const StatusBarBlurScrollHost({
    super.key,
    required this.child,
    this.floatingHeader,
    this.estimatedHeaderHeight = 88.0,
    this.extraBlurFadeHeight = 18.0,
    this.rampDistance = 28.0,
    this.resetKey,
    this.enabledNotifier,
    this.allowZeroTopPadding = false,
  });

  @override
  State<StatusBarBlurScrollHost> createState() => _StatusBarBlurScrollHostState();
}

class _StatusBarBlurScrollHostState extends State<StatusBarBlurScrollHost> {
  final ValueNotifier<int> _blurStep = ValueNotifier<int>(0);
  final GlobalKey _headerKey = GlobalKey();
  late double _measuredHeaderHeight;

  @override
  void initState() {
    super.initState();
    _measuredHeaderHeight = widget.estimatedHeaderHeight;
    if (widget.floatingHeader != null) _scheduleHeaderMeasure();
  }

  @override
  void didUpdateWidget(covariant StatusBarBlurScrollHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetKey != widget.resetKey && _blurStep.value != 0) {
      _blurStep.value = 0;
    }
    if (widget.floatingHeader != null) _scheduleHeaderMeasure();
  }

  @override
  void dispose() {
    _blurStep.dispose();
    super.dispose();
  }

  void _scheduleHeaderMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _headerKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final h = box.size.height;
      if (h > 0 && (h - _measuredHeaderHeight).abs() > 0.5) {
        setState(() => _measuredHeaderHeight = h);
      }
    });
  }

  void _syncStep(ScrollMetrics metrics) {
    if (metrics.axis != Axis.vertical) return;
    final nextStep = ProgressiveStatusBarBlur.stepForScrollOffset(
      metrics.pixels,
      rampDistance: widget.rampDistance,
    );
    if (nextStep != _blurStep.value) {
      _blurStep.value = nextStep;
    }
  }

  bool _handleScroll(ScrollNotification notification) {
    _syncStep(notification.metrics);
    return false;
  }

  bool _handleMetrics(ScrollMetricsNotification notification) {
    _syncStep(notification.metrics);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final notifier = widget.enabledNotifier ?? blurEffectsEnabledNotifier;
    final topPadding = MediaQuery.paddingOf(context).top;
    final hasHeader = widget.floatingHeader != null;
    final headerHeight = hasHeader ? _measuredHeaderHeight : 0.0;

    final content = hasHeader
        ? FloatingTopBarInset(topInset: topPadding + headerHeight, child: widget.child)
        : widget.child;

    return NotificationListener<ScrollNotification>(
      onNotification: _handleScroll,
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: _handleMetrics,
        child: Stack(
          fit: StackFit.expand,
          children: [
            content,
            if (hasHeader)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ValueListenableBuilder<bool>(
                  valueListenable: notifier,
                  builder: (context, blurEnabled, _) {
                    if (blurEnabled) return const SizedBox.shrink();
                    return IgnorePointer(
                      child: SizedBox(
                        key: const Key('status_bar_solid_header_backing'),
                        height: topPadding + headerHeight,
                        child: ColoredBox(color: AppColors.canvasBg),
                      ),
                    );
                  },
                ),
              ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ProgressiveStatusBarBlur(
                extraFadeHeight: hasHeader ? headerHeight + widget.extraBlurFadeHeight : widget.extraBlurFadeHeight,
                enabledNotifier: notifier,
                stepListenable: _blurStep,
                allowZeroTopPadding: hasHeader || widget.allowZeroTopPadding,
              ),
            ),
            if (hasHeader)
              Positioned(
                top: topPadding,
                left: 0,
                right: 0,
                child: KeyedSubtree(
                  key: _headerKey,
                  child: widget.floatingHeader!,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
