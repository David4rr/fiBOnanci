import 'package:fibonanci_app/domain/services/financial_health_service.dart';
import 'package:fibonanci_app/domain/services/safe_to_spend_service.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/modals/health/financial_health_tab.dart';
import 'package:fibonanci_app/presentation/modals/health/health_audit_painters.dart';
import 'package:fibonanci_app/presentation/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

FinancialHealthReport _sampleReport({
  int score = 82,
  HealthTier tier = HealthTier.good,
  double emergencyScore = 70,
  String emergencyDisplay = '2.1 Bulan',
  double emergencyCur = 11000000,
  double emergencyTarget = 15700000,
  double billsScore = 96,
  String billsDisplay = '18%',
  bool billsHealthy = true,
  double savingsScore = 84,
  String savingsDisplay = '24%',
  bool savingsHealthy = true,
  double pacingScore = 80,
  String pacingDisplay = 'Aman',
  double liquid = 18420000,
  double pockets = 6500000,
}) => FinancialHealthReport(
  overallScore: score,
  tier: tier,
  emergencyRunway: HealthPillarMetric(
    title: 'Dana Darurat (Runway)',
    description: 'Cadangan di Kantong Darurat & saldo kas',
    score: emergencyScore,
    displayValue: emergencyDisplay,
    benchmark: 'Ideal: ≥ 3–6 Bulan',
    isHealthy: emergencyScore >= 70,
    allocationRecommendation: 'Isi Rp 4.700.000 menuju 3 bln.',
    currentNominal: emergencyCur,
    targetNominal: emergencyTarget,
  ),
  fixedCommitment: HealthPillarMetric(
    title: 'Beban Tagihan Tetap',
    description: 'Porsi langganan & cicilan dari pemasukan',
    score: billsScore,
    displayValue: billsDisplay,
    benchmark: 'Ideal: ≤ 30%',
    isHealthy: billsHealthy,
    currentNominal: 900000,
    targetNominal: 1500000,
  ),
  savingsMargin: HealthPillarMetric(
    title: 'Margin Tabungan Bersih',
    description: 'Sisa arus kas yang berhasil disimpan',
    score: savingsScore,
    displayValue: savingsDisplay,
    benchmark: 'Ideal: ≥ 20%',
    isHealthy: savingsHealthy,
    currentNominal: 1200000,
    targetNominal: 1000000,
  ),
  spendPacing: HealthPillarMetric(
    title: 'Disiplin Belanja Harian',
    description: 'Kepatuhan pengeluaran terhadap batas aman',
    score: pacingScore,
    displayValue: pacingDisplay,
    benchmark: 'Target: Sangat Aman',
    isHealthy: pacingScore >= 70,
    currentNominal: 141600,
    targetNominal: 2550000,
  ),
  recommendations: const [],
  totalLiquidAssets: liquid,
  totalPocketsAmount: pockets,
);

Widget _wrap(Widget child, {Locale locale = const Locale('id')}) => MaterialApp(
  locale: locale,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  tearDown(() => AppColors.updateBrightness(Brightness.dark));

  testWidgets('renders Alive Editorial hero, orbital, ribbon, spotlight slab, and 3 cardless metrics in Dark mode', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 900 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    AppColors.updateBrightness(Brightness.dark);

    const metrics = SafeToSpendMetrics(
      totalRealBalance: 18420000,
      pendingBills: 900000,
      safeToSpendMonthly: 2550000,
      safeToSpendDaily: 141600,
      daysRemainingInMonth: 18,
      healthStatus: FinancialHealthStatus.comfortable,
    );

    await tester.pumpWidget(_wrap(FinancialHealthTab(report: _sampleReport(), metrics: metrics)));
    await tester.pumpAndSettle();

    expect(find.text('82'), findsOneWidget);
    expect(find.text('Porsi skor dari 4 indikator'), findsOneWidget);
    expect(find.text('kurang 18 poin'), findsOneWidget);
    expect(find.text('+21'), findsNWidgets(2));
    expect(find.text('+24'), findsOneWidget);
    expect(find.text('+16'), findsOneWidget);
    expect(find.text('74% siap pakai'), findsOneWidget);
    expect(find.text('26% tersimpan'), findsOneWidget);
    expect(find.byKey(const ValueKey('health_spotlight_slab_emergency')), findsOneWidget);
    expect(find.text('Isi Kantong'), findsOneWidget);
    expect(find.text('18%'), findsOneWidget);
    expect(find.text('24%'), findsOneWidget);
    expect(find.text('Beban tagihan'), findsOneWidget);
    expect(find.text('Sisa tabungan'), findsOneWidget);
    expect(find.text('Ritme belanja'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is HealthOrbitalPainter), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is HealthBillQuotaPainter), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping spotlight expands in-place showing math impact and tapping cardless metric switches spotlight', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 900 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    AppColors.updateBrightness(Brightness.dark);

    await tester.pumpWidget(_wrap(FinancialHealthTab(report: _sampleReport())));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('health_spotlight_slab_emergency')));
    await tester.pumpAndSettle();

    expect(find.text('Skor 70 × 30% = +21 poin'), findsOneWidget);
    expect(find.text('Target: 82 → 91 (+9)'), findsOneWidget);
    expect(find.text('Buat Kantong'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('health_metric_commitment')),
      120,
      scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)),
    );
    await tester.tap(find.byKey(const ValueKey('health_metric_commitment')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('health_spotlight_slab_commitment')), findsOneWidget);
    expect(find.text('Cek Tagihan'), findsOneWidget);
    expect(find.byKey(const ValueKey('health_metric_emergency')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders Light Soft Sage warning state and narrow 360px zero-data state without overflow', (tester) async {
    tester.view.physicalSize = const Size(360 * 2, 780 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    AppColors.updateBrightness(Brightness.light);

    final zeroReport = _sampleReport(
      score: 0,
      tier: HealthTier.deficit,
      emergencyScore: 0,
      emergencyDisplay: '—',
      emergencyCur: 0,
      emergencyTarget: 0,
      billsScore: 0,
      billsDisplay: '—',
      billsHealthy: false,
      savingsScore: 0,
      savingsDisplay: '—',
      savingsHealthy: false,
      pacingScore: 0,
      pacingDisplay: '—',
      liquid: 0,
      pockets: 0,
    );

    await tester.pumpWidget(_wrap(FinancialHealthTab(report: zeroReport)));
    await tester.pumpAndSettle();

    expect(find.text('0'), findsOneWidget);
    expect(find.text('0% siap pakai'), findsOneWidget);
    expect(find.text('0% tersimpan'), findsOneWidget);
    expect(find.text('Belum cukup data bulan ini'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
