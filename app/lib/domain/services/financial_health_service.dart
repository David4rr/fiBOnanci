import '../../data/database/app_database.dart';
import 'cashflow_analytics_service.dart';
import 'financial_health_models.dart';
import 'financial_health_pillar_builder.dart';
import 'financial_health_recommendations.dart';
import 'safe_to_spend_service.dart';

export 'financial_health_models.dart';

/// Pure Dart domain engine for comprehensive personal finance health diagnostics.
class FinancialHealthService {
  /// Evaluates financial health using strictly active, non-deleted, finite entities
  /// and real expense/income benchmarks (`0.0` / insufficient data when absent).
  static FinancialHealthReport evaluate({
    required List<WalletEntry> wallets,
    required List<PocketEntry> pockets,
    required List<SubscriptionEntry> subscriptions,
    required MonthlyCashflow monthlyCashflow,
    required SafeToSpendMetrics safeToSpend,
    DateTime? referenceDate,
    double? monthlyIncomeTarget,
  }) {
    final activeWallets = wallets.where((w) => !w.isDeleted && w.balance.isFinite).toList();
    final activePockets = pockets.where((p) => !p.isDeleted && p.currentAmount.isFinite && p.currentAmount >= 0).toList();
    final activeSubs = subscriptions.where((s) => !s.isDeleted && s.status == 'active' && s.cost.isFinite && s.cost > 0).toList();

    final totalLiquidAssets = activeWallets.fold<double>(0.0, (s, w) => s + w.balance);
    double totalPocketsAmount = 0.0;
    double emergencyAndRetirementPockets = 0.0;
    double dedicatedEmergencyPocketAmount = 0.0;
    bool hasEmergencyPocket = false;
    for (final p in activePockets) {
      totalPocketsAmount += p.currentAmount;
      if (p.type == 'emergency' || p.type == 'retirement' || p.type == 'savings') {
        emergencyAndRetirementPockets += p.currentAmount;
      }
      if (p.type == 'emergency') {
        dedicatedEmergencyPocketAmount += p.currentAmount;
        hasEmergencyPocket = true;
      }
    }

    final safeExpense = (monthlyCashflow.expense.isFinite && monthlyCashflow.expense > 0) ? monthlyCashflow.expense : 0.0;
    final safeIncome = (monthlyCashflow.income.isFinite && monthlyCashflow.income > 0) ? monthlyCashflow.income : 0.0;
    final cleanCashflow = MonthlyCashflow(income: safeIncome, expense: safeExpense);

    final activeSubSum = activeSubs.fold<double>(0.0, (s, sub) => s + sub.cost);
    final monthlyExpenseBenchmark = safeExpense > 0 ? safeExpense : activeSubSum;
    final monthlyIncomeBenchmark = safeIncome > 0
        ? safeIncome
        : ((monthlyIncomeTarget != null && monthlyIncomeTarget.isFinite && monthlyIncomeTarget > 0)
            ? monthlyIncomeTarget
            : 0.0);

    final emergencyPillar = FinancialHealthPillarBuilder.buildEmergencyPillar(
      totalLiquidAssets: totalLiquidAssets,
      emergencyAndRetirementPockets: emergencyAndRetirementPockets,
      monthlyExpenseBenchmark: monthlyExpenseBenchmark,
      dedicatedEmergencyPocketAmount: dedicatedEmergencyPocketAmount,
      hasEmergencyPocket: hasEmergencyPocket,
    );
    final commitmentPillar = FinancialHealthPillarBuilder.buildCommitmentPillar(
      subscriptions: activeSubs,
      monthlyIncomeBenchmark: monthlyIncomeBenchmark,
    );
    final savingsPillar = FinancialHealthPillarBuilder.buildSavingsPillar(
      monthlyCashflow: cleanCashflow,
      monthlyIncomeBenchmark: monthlyIncomeBenchmark,
    );
    final pacingPillar = FinancialHealthPillarBuilder.buildPacingPillar(safeToSpend: safeToSpend);

    final weightedScore = (0.30 * emergencyPillar.score) +
        (0.25 * commitmentPillar.score) +
        (0.25 * savingsPillar.score) +
        (0.20 * pacingPillar.score);
    final overallScore = weightedScore.isFinite ? weightedScore.round().clamp(0, 100) : 0;

    final HealthTier tier;
    if (overallScore >= 85) {
      tier = HealthTier.excellent;
    } else if (overallScore >= 70) {
      tier = HealthTier.good;
    } else if (overallScore >= 50) {
      tier = HealthTier.caution;
    } else {
      tier = HealthTier.deficit;
    }

    final effectiveEmergencyBuffer = hasEmergencyPocket
        ? dedicatedEmergencyPocketAmount
        : (totalLiquidAssets + emergencyAndRetirementPockets);
    final runwayMonths = monthlyExpenseBenchmark > 0 ? (effectiveEmergencyBuffer / monthlyExpenseBenchmark) : 0.0;
    final totalRecurringBills = commitmentPillar.currentNominal ?? 0.0;
    final commitmentRatio = monthlyIncomeBenchmark > 0 ? (totalRecurringBills / monthlyIncomeBenchmark) * 100.0 : 0.0;
    final netSavings = savingsPillar.currentNominal ?? 0.0;
    final savingsMarginPercent = monthlyIncomeBenchmark > 0 ? (netSavings / monthlyIncomeBenchmark) * 100.0 : 0.0;

    final recs = FinancialHealthRecommendations.generate(
      runwayMonths: runwayMonths,
      commitmentRatio: commitmentRatio,
      savingsMarginPercent: savingsMarginPercent,
      hasExpenseBenchmark: monthlyExpenseBenchmark > 0,
      hasIncomeBenchmark: monthlyIncomeBenchmark > 0,
      safeToSpend: safeToSpend,
      pockets: activePockets,
      totalLiquidAssets: totalLiquidAssets,
      targetEmergency3Months: monthlyExpenseBenchmark * 3,
      currentEmergencyBuffer: effectiveEmergencyBuffer,
      totalRecurringBills: totalRecurringBills,
      maxIdealBills: monthlyIncomeBenchmark * (FinancialHealthPillarBuilder.idealCommitmentMaxPct / 100.0),
      netSavings: netSavings,
      targetSavings: monthlyIncomeBenchmark * (FinancialHealthPillarBuilder.idealSavingsMinPct / 100.0),
      hasEmergencyPocket: hasEmergencyPocket,
    );

    return FinancialHealthReport(
      overallScore: overallScore,
      tier: tier,
      emergencyRunway: emergencyPillar,
      fixedCommitment: commitmentPillar,
      savingsMargin: savingsPillar,
      spendPacing: pacingPillar,
      recommendations: recs,
      totalLiquidAssets: totalLiquidAssets,
      totalPocketsAmount: totalPocketsAmount,
    );
  }
}
