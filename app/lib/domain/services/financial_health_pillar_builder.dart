import '../../data/database/app_database.dart';
import 'cashflow_analytics_service.dart';
import 'financial_health_models.dart';
import 'safe_to_spend_service.dart';

/// Builder calculating concrete financial health pillars with explicit Rupiah allocation targets.
class FinancialHealthPillarBuilder {
  static const double idealCommitmentMaxPct = 30.0;
  static const double idealSavingsMinPct = 20.0;

  static String formatRupiah(double amount) {
    final safe = amount.isFinite ? amount : 0.0;
    final s = safe.round().abs().toString();
    final b = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
      b.write(s[i]);
    }
    return 'Rp ${safe < 0 ? '-' : ''}$b';
  }

  static HealthPillarMetric _insufficient(String title, String desc, String bench, String rec, double current) =>
      HealthPillarMetric(
        title: title, description: desc, score: 0.0, displayValue: '—',
        benchmark: bench, isHealthy: false, allocationRecommendation: rec, currentNominal: current, targetNominal: 0.0,
      );

  /// PILAR 1: DANA DARURAT (RUNWAY) — uses the exact same numerator across score, nominal, and copy.
  static HealthPillarMetric buildEmergencyPillar({
    required double totalLiquidAssets,
    required double emergencyAndRetirementPockets,
    required double monthlyExpenseBenchmark,
    double dedicatedEmergencyPocketAmount = 0.0,
    bool hasEmergencyPocket = false,
  }) {
    final totalEmergencyBuffer = totalLiquidAssets + emergencyAndRetirementPockets;
    final effectiveBuffer = hasEmergencyPocket ? dedicatedEmergencyPocketAmount : totalEmergencyBuffer;
    final desc = hasEmergencyPocket ? 'Cadangan di Kantong Darurat & saldo kas' : 'Kemampuan bertahan jika tanpa pemasukan';
    if (!monthlyExpenseBenchmark.isFinite || monthlyExpenseBenchmark <= 0) {
      return _insufficient(
        'Dana Darurat (Runway)', desc, 'Ideal: ≥ 3–6 Bulan',
        'Belum ada data pengeluaran atau tagihan aktif untuk menghitung runway dana darurat.', effectiveBuffer,
      );
    }

    final runwayMonths = effectiveBuffer / monthlyExpenseBenchmark;
    final double score;
    if (runwayMonths >= 6.0) {
      score = 100.0;
    } else if (runwayMonths >= 3.0) {
      score = 70.0 + ((runwayMonths - 3.0) / 3.0) * 30.0;
    } else if (runwayMonths >= 1.0) {
      score = 40.0 + ((runwayMonths - 1.0) / 2.0) * 30.0;
    } else {
      score = runwayMonths.clamp(0.0, 1.0) * 40.0;
    }

    final target3Months = monthlyExpenseBenchmark * 3;
    final target6Months = monthlyExpenseBenchmark * 6;
    final String rec;
    if (hasEmergencyPocket) {
      if (effectiveBuffer < target3Months) {
        final gap = target3Months - effectiveBuffer;
        final fromBal = totalLiquidAssets >= gap ? ' dari rekening (${formatRupiah(totalLiquidAssets)})' : '';
        rec = 'Di Kantong: ${formatRupiah(effectiveBuffer)} • Rekomendasi isi ${formatRupiah(gap)}$fromBal menuju 3 bln (${formatRupiah(target3Months)})';
      } else if (effectiveBuffer < target6Months) {
        rec = 'Kantong Darurat (${formatRupiah(effectiveBuffer)}) aman 3 bln! • Tambah ${formatRupiah(target6Months - effectiveBuffer)} menuju 6 bln (${formatRupiah(target6Months)})';
      } else {
        rec = 'Kantong Darurat prima (${formatRupiah(effectiveBuffer)})! • Target 6 bln (${formatRupiah(target6Months)}) terpenuhi penuh';
      }
    } else if (effectiveBuffer < target3Months) {
      final gap = target3Months - effectiveBuffer;
      rec = 'Target 3 bln: ${formatRupiah(target3Months)} • Rekomendasi buat Kantong Darurat & isi ${formatRupiah(gap)} (saldo ${formatRupiah(effectiveBuffer)})';
    } else {
      rec = 'Saldo rekening ${formatRupiah(effectiveBuffer)} cukup 3 bln (${formatRupiah(target3Months)}) • Rekomendasi kunci ke Kantong Darurat agar aman';
    }

    return HealthPillarMetric(
      title: 'Dana Darurat (Runway)', description: desc, score: score.clamp(0.0, 100.0),
      displayValue: '${runwayMonths.toStringAsFixed(1)} Bulan', benchmark: 'Ideal: ≥ 3–6 Bulan',
      isHealthy: runwayMonths >= 3.0, allocationRecommendation: rec,
      currentNominal: effectiveBuffer, targetNominal: target3Months,
    );
  }

  /// PILAR 2: BEBAN TAGIHAN TETAP
  static HealthPillarMetric buildCommitmentPillar({
    required List<SubscriptionEntry> subscriptions,
    required double monthlyIncomeBenchmark,
  }) {
    final totalRecurringBills = subscriptions
        .where((s) => !s.isDeleted && s.status == 'active' && s.cost.isFinite && s.cost > 0)
        .fold<double>(0.0, (sum, s) => sum + s.cost);
    if (!monthlyIncomeBenchmark.isFinite || monthlyIncomeBenchmark <= 0) {
      return _insufficient(
        'Beban Tagihan Tetap', 'Porsi langganan & cicilan dari pemasukan', 'Ideal: ≤ 30%',
        'Belum ada data pemasukan atau target bulanan untuk menilai rasio tagihan.', totalRecurringBills,
      );
    }

    final commitmentRatio = (totalRecurringBills / monthlyIncomeBenchmark) * 100.0;
    final double score;
    if (commitmentRatio <= 20.0) {
      score = 100.0;
    } else if (commitmentRatio <= idealCommitmentMaxPct) {
      score = 80.0 + ((idealCommitmentMaxPct - commitmentRatio) / 10.0) * 20.0;
    } else if (commitmentRatio <= 50.0) {
      score = 50.0 + ((50.0 - commitmentRatio) / 20.0) * 30.0;
    } else {
      score = (100.0 - commitmentRatio).clamp(10.0, 50.0);
    }

    final maxIdealBills = monthlyIncomeBenchmark * (idealCommitmentMaxPct / 100.0);
    final isHealthy = commitmentRatio <= idealCommitmentMaxPct;
    final rec = isHealthy
        ? 'Tagihan ${formatRupiah(totalRecurringBills)}/bln • Batas ideal 30%: Maks ${formatRupiah(maxIdealBills)}/bln (Sangat Aman)'
        : 'Tagihan ${formatRupiah(totalRecurringBills)}/bln lewat 30% (${formatRupiah(maxIdealBills)}/bln) • Pangkas ${formatRupiah(totalRecurringBills - maxIdealBills)}';

    return HealthPillarMetric(
      title: 'Beban Tagihan Tetap', description: 'Porsi langganan & cicilan dari pemasukan', score: score.clamp(0.0, 100.0),
      displayValue: '${commitmentRatio.toStringAsFixed(0)}%', benchmark: 'Ideal: ≤ 30%',
      isHealthy: isHealthy, allocationRecommendation: rec,
      currentNominal: totalRecurringBills, targetNominal: maxIdealBills,
    );
  }

  /// PILAR 3: MARGIN TABUNGAN BERSIH
  static HealthPillarMetric buildSavingsPillar({
    required MonthlyCashflow monthlyCashflow,
    required double monthlyIncomeBenchmark,
  }) {
    final netSavings = monthlyCashflow.income - monthlyCashflow.expense;
    if (!monthlyIncomeBenchmark.isFinite || monthlyIncomeBenchmark <= 0) {
      return _insufficient(
        'Margin Tabungan Bersih', 'Sisa arus kas yang berhasil disimpan', 'Ideal: ≥ 20%',
        'Belum ada data pemasukan atau target bulanan untuk menghitung margin tabungan.', netSavings,
      );
    }

    final savingsMarginPercent = (netSavings / monthlyIncomeBenchmark) * 100.0;
    final double score;
    if (savingsMarginPercent >= idealSavingsMinPct) {
      score = 100.0;
    } else if (savingsMarginPercent >= 10.0) {
      score = 70.0 + ((savingsMarginPercent - 10.0) / 10.0) * 30.0;
    } else if (savingsMarginPercent >= 0.0) {
      score = 40.0 + (savingsMarginPercent / 10.0) * 30.0;
    } else {
      score = (40.0 + savingsMarginPercent).clamp(0.0, 40.0);
    }

    final targetSavings = monthlyIncomeBenchmark * (idealSavingsMinPct / 100.0);
    final isHealthy = savingsMarginPercent >= idealSavingsMinPct;
    final rec = isHealthy
        ? 'Tabungan ${formatRupiah(netSavings)}/bln • Target 20% (${formatRupiah(targetSavings)}/bln) tercapai prima!'
        : (netSavings > 0
            ? 'Tabungan ${formatRupiah(netSavings)}/bln • Rekomendasi tambah ${formatRupiah(targetSavings - netSavings)}/bln menuju 20%'
            : 'Arus kas defisit • Rem belanja agar bisa menabung target 20% (${formatRupiah(targetSavings)}/bln)');

    return HealthPillarMetric(
      title: 'Margin Tabungan Bersih', description: 'Sisa arus kas yang berhasil disimpan', score: score.clamp(0.0, 100.0),
      displayValue: '${savingsMarginPercent.toStringAsFixed(0)}%', benchmark: 'Ideal: ≥ 20%',
      isHealthy: isHealthy, allocationRecommendation: rec,
      currentNominal: netSavings, targetNominal: targetSavings,
    );
  }

  /// PILAR 4: SPEND PACING
  static HealthPillarMetric buildPacingPillar({required SafeToSpendMetrics safeToSpend}) {
    final noFinancialData =
        safeToSpend.totalRealBalance <= 0 && safeToSpend.operationalBalance <= 0 && safeToSpend.pendingBills <= 0;
    if (noFinancialData) {
      return _insufficient(
        'Disiplin Belanja Harian', 'Kepatuhan pengeluaran terhadap batas aman', 'Target: Sangat Aman',
        'Tambahkan saldo rekening untuk mulai memantau batas belanja harian.', 0.0,
      );
    }
    final score = switch (safeToSpend.healthStatus) {
      FinancialHealthStatus.comfortable => 100.0,
      FinancialHealthStatus.caution => 65.0,
      FinancialHealthStatus.deficit => 25.0,
    };
    final rec = switch (safeToSpend.healthStatus) {
      FinancialHealthStatus.comfortable =>
        'Batas belanja aman ${formatRupiah(safeToSpend.safeToSpendDaily)}/hari • Sisa Safe-to-Spend: ${formatRupiah(safeToSpend.safeToSpendMonthly)}',
      FinancialHealthStatus.caution =>
        'Pacing waspada • Jaga belanja maksimal ${formatRupiah(safeToSpend.safeToSpendDaily)}/hari agar saldo tidak tergerus',
      FinancialHealthStatus.deficit => 'Anggaran defisit • Tunda pengeluaran variabel dan dahulukan kebutuhan esensial',
    };
    return HealthPillarMetric(
      title: 'Disiplin Belanja Harian', description: 'Kepatuhan pengeluaran terhadap batas aman', score: score,
      displayValue: safeToSpend.statusLabel, benchmark: 'Target: Sangat Aman',
      isHealthy: safeToSpend.healthStatus == FinancialHealthStatus.comfortable,
      allocationRecommendation: rec, currentNominal: safeToSpend.safeToSpendDaily, targetNominal: safeToSpend.safeToSpendMonthly,
    );
  }
}
