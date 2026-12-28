import 'package:flutter/material.dart';

import '../../../data/database/app_database.dart';
import '../../../l10n/app_localizations.dart';

enum CategoryBranchTier {
  frequent,   // >= 5 tx
  occasional, // 1..4 tx
  unused,     // 0 tx
}

extension CategoryBranchTierLabel on CategoryBranchTier {
  String label(AppLocalizations l10n) => switch (this) {
    CategoryBranchTier.frequent => l10n.catBranchFrequent,
    CategoryBranchTier.occasional => l10n.catBranchOccasional,
    CategoryBranchTier.unused => l10n.catBranchUnused,
  };
}

class CategoryNodeStats {
  final CategoryEntry category;
  final Color color;
  final int txCount;
  final double totalAmount;
  final double share; // 0..1 of all tx counts in this type
  final CategoryBranchTier tier;

  const CategoryNodeStats({
    required this.category,
    required this.color,
    required this.txCount,
    required this.totalAmount,
    required this.share,
    required this.tier,
  });

  double get stemWeight => switch (tier) {
    CategoryBranchTier.unused => 1.3,
    CategoryBranchTier.occasional => (1.8 + share * 2.4).clamp(1.8, 2.8),
    CategoryBranchTier.frequent => (2.6 + share * 4.0).clamp(2.6, 4.2),
  };

  double get orbDiameter => switch (tier) {
    CategoryBranchTier.frequent => 50.0,
    CategoryBranchTier.occasional => 44.0,
    CategoryBranchTier.unused => 40.0,
  };
}

class CategoryFlowTreeData {
  final int totalTxCount;
  final double totalAmount;
  final List<CategoryNodeStats> frequent;
  final List<CategoryNodeStats> occasional;
  final List<CategoryNodeStats> unused;
  final Map<String, CategoryNodeStats> byId;

  const CategoryFlowTreeData({
    required this.totalTxCount,
    required this.totalAmount,
    required this.frequent,
    required this.occasional,
    required this.unused,
    required this.byId,
  });

  List<CategoryNodeStats> nodesFor(CategoryBranchTier tier) => switch (tier) {
    CategoryBranchTier.frequent => frequent,
    CategoryBranchTier.occasional => occasional,
    CategoryBranchTier.unused => unused,
  };

  int branchTxCount(CategoryBranchTier tier) =>
      nodesFor(tier).fold<int>(0, (s, n) => s + n.txCount);

  int branchSharePct(CategoryBranchTier tier) {
    if (totalTxCount <= 0) return 0;
    return ((branchTxCount(tier) / totalTxCount) * 100).round().clamp(0, 100);
  }

  double branchStrokeWidth(CategoryBranchTier tier) {
    if (tier == CategoryBranchTier.unused || totalTxCount <= 0) return 1.3;
    final frac = branchTxCount(tier) / totalTxCount;
    return (1.6 + frac * 3.8).clamp(1.6, 4.4);
  }

  static Color parseColor(String hex, {Color fallback = const Color(0xFFD4F442)}) {
    final cleaned = hex.replaceAll('#', '').trim();
    final val = int.tryParse(cleaned.length == 6 ? 'FF$cleaned' : cleaned, radix: 16);
    return val != null ? Color(val) : fallback;
  }

  static CategoryFlowTreeData build({
    required List<CategoryEntry> categories,
    required List<TransactionEntry> transactions,
  }) {
    final validIds = {for (final c in categories) c.id};
    final counts = <String, int>{};
    final totals = <String, double>{};
    int totalTx = 0;
    double totalAmt = 0.0;

    for (final tx in transactions) {
      if (tx.isDeleted || !validIds.contains(tx.categoryId)) continue;
      final amt = tx.amount.isFinite ? tx.amount : 0.0;
      counts[tx.categoryId] = (counts[tx.categoryId] ?? 0) + 1;
      totals[tx.categoryId] = (totals[tx.categoryId] ?? 0.0) + amt;
      totalTx++;
      totalAmt += amt;
    }

    final frequent = <CategoryNodeStats>[];
    final occasional = <CategoryNodeStats>[];
    final unused = <CategoryNodeStats>[];
    final byId = <String, CategoryNodeStats>{};

    for (final c in categories) {
      final cnt = counts[c.id] ?? 0;
      final amt = totals[c.id] ?? 0.0;
      final share = totalTx > 0 ? (cnt / totalTx) : 0.0;
      final tier = cnt >= 5
          ? CategoryBranchTier.frequent
          : (cnt >= 1 ? CategoryBranchTier.occasional : CategoryBranchTier.unused);
      final node = CategoryNodeStats(
        category: c,
        color: parseColor(c.colorHex),
        txCount: cnt,
        totalAmount: amt,
        share: share,
        tier: tier,
      );
      byId[c.id] = node;
      switch (tier) {
        case CategoryBranchTier.frequent:
          frequent.add(node);
        case CategoryBranchTier.occasional:
          occasional.add(node);
        case CategoryBranchTier.unused:
          unused.add(node);
      }
    }

    int byWeight(CategoryNodeStats a, CategoryNodeStats b) {
      final cmp = b.txCount.compareTo(a.txCount);
      return cmp != 0 ? cmp : b.totalAmount.compareTo(a.totalAmount);
    }

    frequent.sort(byWeight);
    occasional.sort(byWeight);
    unused.sort((a, b) => a.category.name.toLowerCase().compareTo(b.category.name.toLowerCase()));

    return CategoryFlowTreeData(
      totalTxCount: totalTx,
      totalAmount: totalAmt,
      frequent: frequent,
      occasional: occasional,
      unused: unused,
      byId: byId,
    );
  }
}
