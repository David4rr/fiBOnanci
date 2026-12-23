import 'dart:math' as math;

import 'overlapping_deck_item.dart';

/// Pure layout calculations for [StackedCardDeckScrollList] supporting both
/// internal scrolling and outer-scroll Passbook card docking.
class OverlappingDeckMath {
  static const double cardStep = OverlappingDeckItem.cardStep;
  static const double collapsedHeight = OverlappingDeckItem.collapsedHeight;
  static const double expandedHeight = OverlappingDeckItem.expandedHeight;
  static const double expandDisplacement = OverlappingDeckItem.expandDisplacement;
  static const double dockStep = 14.0;
  static const int maxDockedHeaders = 4;

  static double maxInternalScroll(int count, String? expandedId, double viewportHeight, double bottomPadding) {
    if (count == 0) return 0.0;
    final isExp = expandedId != null;
    final total = (count - 1) * cardStep +
        (isExp && count > 1 ? expandDisplacement : 0.0) +
        (isExp ? expandedHeight : collapsedHeight);
    final natural = total - (viewportHeight - bottomPadding);
    return count > 1
        ? math.max(natural, isExp ? expandDisplacement : (count - 1) * cardStep)
        : math.max(0.0, natural);
  }

  /// Maximum downward dock translation before earlier cards collide with the last card.
  static double maxOuterDockOffset(int count, int expandedIdx) {
    if (count <= 1) return 0.0;
    final lastIdx = count - 1;
    final lastNatural = naturalTop(lastIdx, expandedIdx);
    final lastDock = math.min(lastIdx, maxDockedHeaders) * dockStep;
    return math.max(0.0, lastNatural - lastDock);
  }

  static double naturalTop(int index, int expandedIdx) {
    if (expandedIdx >= 0 && index > expandedIdx) return index * cardStep + expandDisplacement;
    return index * cardStep;
  }

  static double cardTop({
    required int index,
    required int expandedIdx,
    required bool internalScroll,
    required double internalOffset,
    required double outerDockOffset,
  }) {
    final base = naturalTop(index, expandedIdx);
    final dockY = math.min(index, maxDockedHeaders) * dockStep;
    return internalScroll ? math.max(base - internalOffset, dockY) : math.max(base, outerDockOffset + dockY);
  }

  static List<int> visibleIndices({
    required int count,
    required int expandedIdx,
    required bool internalScroll,
    required double internalOffset,
    required double viewportHeight,
  }) {
    if (count <= 0) return const [];
    if (!internalScroll) return [for (var i = 0; i < count; i++) i];
    final firstVis = (((internalOffset - expandedHeight) / cardStep).floor() - 2).clamp(0, count - 1);
    final lastVis = (((internalOffset + viewportHeight) / cardStep).ceil() + 2).clamp(0, count - 1);
    return <int>{
      for (var i = 0; i <= math.min(maxDockedHeaders, count - 1); i++) i,
      for (var i = firstVis; i <= lastVis; i++) i,
      if (expandedIdx >= 0 && expandedIdx < count) expandedIdx,
    }.toList()
      ..sort();
  }
}
