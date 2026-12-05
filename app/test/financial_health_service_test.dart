import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/domain/services/cashflow_analytics_service.dart';
import 'package:fibonanci_app/domain/services/financial_health_service.dart';
import 'package:fibonanci_app/domain/services/safe_to_spend_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FinancialHealthService Unit Tests', () {
    final fixedNow = DateTime(2026, 8, 30);

    final mockWallets = [
      WalletEntry(
        id: 'w1',
        name: 'BCA Utama',
        type: 'bank',
        currency: 'IDR',
        balance: 15000000.0, // 15 Juta
        colorHex: '#005E54',
        iconName: 'bank',
        createdAt: fixedNow,
        updatedAt: fixedNow,
        isSynced: false,
        isDeleted: false,
      ),
    ];

    final mockSubscriptions = [
      SubscriptionEntry(
        id: 's1',
        walletId: 'w1',
        categoryId: 'c1',
        title: 'Kost Bulanan',
        cost: 1500000.0, // 1.5 Juta
        billingCycle: 'monthly',
        dueDay: 1,
        nextDueDate: DateTime(2026, 8, 1),
        autoDeduct: false,
        status: 'active',
        lastPaidDate: null,
        isInstallment: false,
        paidCycles: 0,
        createdAt: fixedNow,
        updatedAt: fixedNow,
        isSynced: false,
        isDeleted: false,
      ),
    ];

    test('Computes excellent health tier when runway and savings margin are strong', () {
      final pockets = [
        PocketEntry(
          id: 'p1',
          name: 'Dana Darurat',
          type: 'emergency',
          targetAmount: 20000000.0,
          currentAmount: 10000000.0, // 10 Juta
          colorHex: '#7DF24E',
          iconName: 'emergency',
          targetDate: null,
          linkedWalletId: 'w1',
          notes: null,
          createdAt: fixedNow,
          updatedAt: fixedNow,
          isSynced: false,
          isDeleted: false,
          autoSweepSurplus: false,
          reminderEnabled: true,
        ),
      ];

      const monthlyCashflow = MonthlyCashflow(
        income: 10000000.0,  // 10 Juta
        expense: 3000000.0,  // 3 Juta (70% savings margin)
      );

      final safeToSpend = SafeToSpendService.calculate(
        wallets: mockWallets,
        subscriptions: mockSubscriptions,
        referenceDate: fixedNow,
      );

      final report = FinancialHealthService.evaluate(
        wallets: mockWallets,
        pockets: pockets,
        subscriptions: mockSubscriptions,
        monthlyCashflow: monthlyCashflow,
        safeToSpend: safeToSpend,
        referenceDate: fixedNow,
      );

      expect(report.tier, anyOf(HealthTier.excellent, HealthTier.good));
      expect(report.overallScore, greaterThanOrEqualTo(80));
      expect(report.emergencyRunway.isHealthy, isTrue);
      expect(report.fixedCommitment.isHealthy, isTrue);
      expect(report.savingsMargin.isHealthy, isTrue);
      expect(report.totalPocketsAmount, 10000000.0);
    });

    test('Computes deficit health tier when bills exceed income and no emergency runway', () {
      final emptyWallets = [
        WalletEntry(
          id: 'w2',
          name: 'Dompet Kering',
          type: 'ewallet',
          currency: 'IDR',
          balance: 100000.0, // 100k
          colorHex: '#EF4444',
          iconName: 'wallet',
          createdAt: fixedNow,
          updatedAt: fixedNow,
          isSynced: false,
          isDeleted: false,
        ),
      ];

      final heavySubscriptions = [
        SubscriptionEntry(
          id: 's2',
          walletId: 'w2',
          categoryId: 'c1',
          title: 'Cicilan Mobil & Pinjol',
          cost: 5000000.0, // 5 Juta
          billingCycle: 'monthly',
          dueDay: 5,
          nextDueDate: DateTime(2026, 8, 5),
          autoDeduct: false,
          status: 'active',
          lastPaidDate: null,
          isInstallment: false,
          paidCycles: 0,
          createdAt: fixedNow,
          updatedAt: fixedNow,
          isSynced: false,
          isDeleted: false,
        ),
      ];

      const cashflowDeficit = MonthlyCashflow(
        income: 2000000.0,  // 2 Juta
        expense: 4500000.0, // 4.5 Juta (Defisit berat)
      );

      final safeToSpend = SafeToSpendService.calculate(
        wallets: emptyWallets,
        subscriptions: heavySubscriptions,
        referenceDate: fixedNow,
      );

      final report = FinancialHealthService.evaluate(
        wallets: emptyWallets,
        pockets: const [],
        subscriptions: heavySubscriptions,
        monthlyCashflow: cashflowDeficit,
        safeToSpend: safeToSpend,
        referenceDate: fixedNow,
      );

      expect(report.tier, anyOf(HealthTier.caution, HealthTier.deficit));
      expect(report.overallScore, lessThan(60));
      expect(report.emergencyRunway.isHealthy, isFalse);
      expect(report.emergencyRunway.allocationRecommendation, contains('Target 3 bln:'));
      expect(report.fixedCommitment.allocationRecommendation, contains('Tagihan'));
      expect(report.savingsMargin.allocationRecommendation, contains('Arus kas defisit'));
      expect(report.spendPacing.allocationRecommendation, contains('Anggaran defisit'));
      expect(report.recommendations, isNotEmpty);
    });

    test('Generates user-friendly concrete Rupiah recommendations for 3-6 months emergency runway', () {
      const cashflow = MonthlyCashflow(
        income: 10000000.0,  // 10 Juta
        expense: 4000000.0,  // 4 Juta pengeluaran bulanan
      );

      final safeToSpend = SafeToSpendService.calculate(
        wallets: mockWallets, // Saldo: 15 Juta
        subscriptions: mockSubscriptions, // Tagihan: 1.5 Juta
        referenceDate: fixedNow,
      );

      // Total buffer = 15 Juta. Target 3 bln = 12 Juta. Target 6 bln = 24 Juta.
      final report = FinancialHealthService.evaluate(
        wallets: mockWallets,
        pockets: const [],
        subscriptions: mockSubscriptions,
        monthlyCashflow: cashflow,
        safeToSpend: safeToSpend,
        referenceDate: fixedNow,
      );

      // Scenario A: Without dedicated emergency pocket -> tells user to lock it into pocket
      expect(report.emergencyRunway.displayValue, '3.8 Bulan');
      expect(report.emergencyRunway.allocationRecommendation, contains('Saldo rekening Rp 15.000.000 cukup 3 bln (Rp 12.000.000)'));
      expect(report.emergencyRunway.allocationRecommendation, contains('Rekomendasi kunci ke Kantong Darurat agar aman'));

      // Scenario B: With dedicated emergency pocket (e.g. 8 Juta, target 3 bln = 12 Juta)
      final emergencyPocket = [
        PocketEntry(
          id: 'p_em',
          name: 'Dana Darurat Siaga',
          type: 'emergency',
          targetAmount: 24000000.0,
          currentAmount: 8000000.0, // 8 Juta di kantong darurat
          colorHex: '#7DF24E',
          iconName: 'emergency',
          targetDate: null,
          linkedWalletId: 'w1',
          notes: null,
          createdAt: fixedNow,
          updatedAt: fixedNow,
          isSynced: false,
          isDeleted: false,
          autoSweepSurplus: false,
          reminderEnabled: true,
        ),
      ];

      final reportWithPocket = FinancialHealthService.evaluate(
        wallets: mockWallets, // Saldo: 15 Juta
        pockets: emergencyPocket,
        subscriptions: mockSubscriptions,
        monthlyCashflow: cashflow,
        safeToSpend: safeToSpend,
        referenceDate: fixedNow,
      );

      expect(reportWithPocket.emergencyRunway.allocationRecommendation, contains('Di Kantong: Rp 8.000.000'));
      expect(reportWithPocket.emergencyRunway.allocationRecommendation, contains('Rekomendasi isi Rp 4.000.000 dari rekening'));
      expect(reportWithPocket.emergencyRunway.allocationRecommendation, contains('menuju 3 bln (Rp 12.000.000)'));

      // Fixed bills: 1.5 Juta vs 30% dari 10 Juta = Maks 3 Juta
      expect(report.fixedCommitment.allocationRecommendation, contains('Tagihan Rp 1.500.000/bln'));
      expect(report.fixedCommitment.allocationRecommendation, contains('Maks Rp 3.000.000/bln (Sangat Aman)'));

      // Net savings: 6 Juta vs 20% dari 10 Juta = 2 Juta
      expect(report.savingsMargin.allocationRecommendation, contains('Tabungan Rp 6.000.000/bln'));
      expect(report.savingsMargin.allocationRecommendation, contains('Target 20% (Rp 2.000.000/bln) tercapai prima!'));
    });
  });
}
