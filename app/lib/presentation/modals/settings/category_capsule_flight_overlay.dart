import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/category_icon_resolver.dart';

/// GPU-composited capsule flight overlay that holds seamlessly at [fromRect]
/// until [targetNotifier] resolves the exact destination capsule [Rect],
/// eliminating any 1-frame gap or imprecise landing.
class CategoryCapsuleFlightOverlay {
  CategoryCapsuleFlightOverlay._();

  static VoidCallback fly({
    required OverlayState overlay,
    required Rect fromRect,
    required ValueNotifier<Rect?> targetNotifier,
    required Color color,
    required String iconId,
    VoidCallback? onArrive,
  }) {
    late OverlayEntry entry;
    var cleaned = false;
    void cleanup() {
      if (cleaned) return;
      cleaned = true;
      targetNotifier.dispose();
      if (entry.mounted) entry.remove();
    }
    entry = OverlayEntry(
      builder: (_) => _FlightCapsuleWidget(
        fromRect: fromRect,
        targetNotifier: targetNotifier,
        color: color,
        iconId: iconId,
        onComplete: () {
          onArrive?.call();
          cleanup();
        },
      ),
    );
    overlay.insert(entry);
    return cleanup;
  }
}

class _FlightCapsuleWidget extends StatefulWidget {
  final Rect fromRect;
  final ValueNotifier<Rect?> targetNotifier;
  final Color color;
  final String iconId;
  final VoidCallback onComplete;

  const _FlightCapsuleWidget({
    required this.fromRect,
    required this.targetNotifier,
    required this.color,
    required this.iconId,
    required this.onComplete,
  });

  @override
  State<_FlightCapsuleWidget> createState() => _FlightCapsuleWidgetState();
}

class _FlightCapsuleWidgetState extends State<_FlightCapsuleWidget> with SingleTickerProviderStateMixin {
  static const _appleCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  late final AnimationController _ctrl;
  Rect? _toRect;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 380))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.onComplete();
      });
    widget.targetNotifier.addListener(_onTargetReady);
    if (widget.targetNotifier.value != null) _onTargetReady();
  }

  void _onTargetReady() {
    final target = widget.targetNotifier.value;
    if (target == null || _toRect != null) return;
    _toRect = target;
    _ctrl.forward();
  }

  @override
  void dispose() {
    widget.targetNotifier.removeListener(_onTargetReady);
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkIcon = ThemeData.estimateBrightnessForColor(widget.color) == Brightness.light;
    final fromW = widget.fromRect.width.clamp(1.0, double.infinity);
    final fromH = widget.fromRect.height.clamp(1.0, double.infinity);

    final iconWidget = Icon(
      CategoryIconResolver.mapCategoryIcon(widget.iconId),
      size: 22,
      color: isDarkIcon ? AppColors.textDarkPrimary : AppColors.textWhite,
    );

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        child: iconWidget,
        builder: (context, child) {
          final dest = _toRect ?? widget.fromRect;
          final t = _appleCurve.transform(_ctrl.value);
          final cx = lerpDouble(widget.fromRect.center.dx, dest.center.dx, t)!;
          final cy = lerpDouble(widget.fromRect.center.dy, dest.center.dy, t)!;
          final w = lerpDouble(fromW, dest.width.clamp(1.0, double.infinity), t)!;
          final h = lerpDouble(fromH, dest.height.clamp(1.0, double.infinity), t)!;

          return Stack(
            children: [
              Positioned(
                left: cx - w / 2,
                top: cy - h / 2,
                child: Container(
                  width: w,
                  height: h,
                  decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(999)),
                  child: Center(child: child),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
