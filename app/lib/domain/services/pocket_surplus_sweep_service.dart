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
/// Celengan Impian pockets (`autoSweepSurplus == true`) via lossless water-fill.
class PocketSurplusSweepService {
  static const double maxSweepAmount = 1e13;

  static List<PocketSweepAllocation> calculateSweep({
    required double leftoverSurplus,
    required List<PocketEntry> pockets,
  }) {
    if (!leftoverSurplus.isFinite || leftoverSurplus <= 0 || leftoverSurplus > maxSweepAmount) {
      return const [];
    }
    final totalUnits = leftoverSurplus.floor();
    if (totalUnits <= 0) return const [];

    final eligible = pockets.where((p) {
      if (p.isDeleted || !p.autoSweepSurplus) return false;
      if (!p.currentAmount.isFinite || p.currentAmount < 0) return false;
      final target = p.targetAmount;
      if (target != null && (!target.isFinite || target <= 0 || (target - p.currentAmount).floor() <= 0)) {
        return false;
      }
      return true;
    }).toList();
    if (eligible.isEmpty) return const [];

    final caps = <String, int?>{
      for (final p in eligible) p.id: p.targetAmount == null ? null : (p.targetAmount! - p.currentAmount).floor(),
    };
    final allocated = <String, int>{for (final p in eligible) p.id: 0};
    var remaining = totalUnits;
    var open = List<PocketEntry>.from(eligible);

    while (remaining > 0 && open.isNotEmpty) {
      final base = remaining ~/ open.length;
      final rem = remaining % open.length;
      var distributed = 0;
      final nextOpen = <PocketEntry>[];
      for (var i = 0; i < open.length; i++) {
        final p = open[i];
        final want = base + (i < rem ? 1 : 0);
        final cap = caps[p.id];
        final room = cap == null ? want : cap - allocated[p.id]!;
        final give = want < room ? want : room;
        if (give > 0) {
          allocated[p.id] = allocated[p.id]! + give;
          distributed += give;
        }
        if (cap == null || allocated[p.id]! < cap) nextOpen.add(p);
      }
      if (distributed == 0) break;
      remaining -= distributed;
      open = nextOpen;
    }

    return [
      for (final p in eligible)
        if ((allocated[p.id] ?? 0) > 0)
          PocketSweepAllocation(
            pocket: p,
            amount: allocated[p.id]!.toDouble(),
            reachesTarget: caps[p.id] != null && allocated[p.id]! >= caps[p.id]!,
          ),
    ];
  }
}
