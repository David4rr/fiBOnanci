import '../../data/database/app_database.dart';

class PocketSweepAllocation {
  final PocketEntry pocket;
  final double amount;
  final bool reachesTarget;

  const PocketSweepAllocation({
    required this.pocket,
    required this.amount,
    required this.reachesTarget,
  });
}

/// Pure Dart engine distributing daily Safe-to-Spend surplus across eligible
/// Celengan Impian pockets (`autoSweepSurplus == true`).
class PocketSurplusSweepService {
  static List<PocketSweepAllocation> calculateSweep({
    required double leftoverSurplus,
    required List<PocketEntry> pockets,
  }) {
    if (!leftoverSurplus.isFinite || leftoverSurplus <= 0) return const [];
    final totalUnits = leftoverSurplus.floor();
    if (totalUnits <= 0) return const [];

    final eligible = pockets.where((p) {
      if (p.isDeleted || !p.autoSweepSurplus) return false;
      if (p.targetAmount != null && p.currentAmount >= p.targetAmount!) return false;
      return true;
    }).toList();
    if (eligible.isEmpty) return const [];

    final count = eligible.length;
    final baseShare = totalUnits ~/ count;
    final remainder = totalUnits % count;
    final allocations = <PocketSweepAllocation>[];

    for (var i = 0; i < count; i++) {
      final p = eligible[i];
      var share = (baseShare + (i < remainder ? 1 : 0)).toDouble();
      if (share <= 0) continue;

      var reachesTarget = false;
      if (p.targetAmount != null) {
        final remainingToTarget = (p.targetAmount! - p.currentAmount).floorToDouble();
        if (remainingToTarget <= 0) continue;
        if (share >= remainingToTarget) {
          share = remainingToTarget;
          reachesTarget = true;
        }
      }

      allocations.add(PocketSweepAllocation(
        pocket: p,
        amount: share,
        reachesTarget: reachesTarget,
      ));
    }

    return allocations;
  }
}
