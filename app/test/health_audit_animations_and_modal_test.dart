import 'package:drift/native.dart';
import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/domain/services/financial_health_service.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/modals/health/financial_health_tab.dart';
import 'package:fibonanci_app/presentation/modals/health/health_audit_animations.dart';
import 'package:fibonanci_app/presentation/modals/health/health_audit_painters.dart';
import 'package:fibonanci_app/presentation/modals/pocket/add_pocket_form.dart';
import 'package:fibonanci_app/presentation/screens/subscription_screen.dart';
import 'package:fibonanci_app/presentation/theme/app_colors.dart';
import 'package:fibonanci_app/presentation/widgets/common/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

FinancialHealthReport _report() => const FinancialHealthReport(
      overallScore: 80,
      tier: HealthTier.good,
      emergencyRunway: HealthPillarMetric(
        title: 'Dana Darurat',
        description: 'Runway',
        score: 70,
        displayValue: '2.1 Bulan',
        benchmark: 'Ideal: >= 3 Bulan',
        isHealthy: true,
        currentNominal: 10000000,
        targetNominal: 15000000,
      ),
      fixedCommitment: HealthPillarMetric(
        title: 'Beban Tagihan',
        description: 'Tagihan',
        score: 90,
        displayValue: '18%',
        benchmark: 'Ideal: <= 30%',
        isHealthy: true,
        currentNominal: 900000,
        targetNominal: 1500000,
      ),
      savingsMargin: HealthPillarMetric(
        title: 'Margin Tabungan',
        description: 'Tabungan',
        score: 85,
        displayValue: '24%',
        benchmark: 'Ideal: >= 20%',
        isHealthy: true,
        currentNominal: 1200000,
        targetNominal: 1000000,
      ),
      spendPacing: HealthPillarMetric(
        title: 'Disiplin Belanja',
        description: 'Belanja',
        score: 80,
        displayValue: 'Aman',
        benchmark: 'Target: Aman',
        isHealthy: true,
        currentNominal: 100000,
        targetNominal: 2000000,
      ),
      recommendations: [],
      totalLiquidAssets: 12000000,
      totalPocketsAmount: 6000000,
    );

Widget _app(Widget child, {bool disableAnimations = false}) => MaterialApp(
      locale: const Locale('id'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(size: const Size(390, 900), disableAnimations: disableAnimations),
        child: Scaffold(body: child),
      ),
    );

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  tearDown(() => AppColors.updateBrightness(Brightness.dark));

  testWidgets('bars, orbital rings, and bill quota dial animate smoothly from 0 to target', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 900 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(_app(FinancialHealthTab(report: _report())));
    await tester.pump();

    HealthOrbitalPainter orbital() =>
        tester.widget<CustomPaint>(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is HealthOrbitalPainter)).painter! as HealthOrbitalPainter;
    HealthBillQuotaPainter dial() =>
        tester.widget<CustomPaint>(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is HealthBillQuotaPainter)).painter! as HealthBillQuotaPainter;

    expect(orbital().rings.first.progress, closeTo(0.0, 0.001));
    expect(dial().ratioFraction, closeTo(0.0, 0.001));

    await tester.pump(const Duration(milliseconds: 220));
    final midRing = orbital().rings.first.progress;
    final midDial = dial().ratioFraction;
    expect(midRing, greaterThan(0.0));
    expect(midRing, lessThan(0.70));
    expect(midDial, greaterThan(0.0));
    expect(midDial, lessThan(0.18));

    await tester.pumpAndSettle();
    expect(orbital().rings.first.progress, closeTo(0.70, 0.001));
    expect(dial().ratioFraction, closeTo(0.18, 0.001));
    expect(find.byType(HealthAnimatedBar), findsWidgets);
  });

  testWidgets('HealthEntranceReveal skips animation when reduced motion is enabled', (tester) async {
    await tester.pumpWidget(_app(
      const HealthEntranceReveal(
        delay: Duration(milliseconds: 200),
        child: Text('Instant'),
      ),
      disableAnimations: true,
    ));
    expect(find.text('Instant'), findsOneWidget);
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
  });

  testWidgets('Cek Tagihan and other CTAs navigate inline via SmoothPageView without opening new modals', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 900 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final db = AppDatabase(NativeDatabase.memory());
    final repo = DriftFinanceRepository(db);
    final bloc = FinanceBloc(repository: repo);
    addTearDown(() async {
      await bloc.close();
      await db.close();
    });

    bloc.add(const LoadFinanceData());
    await bloc.stream.firstWhere((s) => s.status == FinanceStatus.success);

    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: _app(FinancialHealthTab(report: _report())),
      ),
    );
    await tester.pumpAndSettle();

    // Switch spotlight to commitment (Cek Tagihan) and tap CTA -> inline SubscriptionScreen, zero new modal.
    await tester.tap(find.byKey(const ValueKey('health_ribbon_commitment')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cek Tagihan'));
    await tester.pumpAndSettle();

    expect(find.byType(ExpandableModalSheet), findsNothing);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byWidgetPredicate((w) => w is SubscriptionScreen && !w.showHeader), findsOneWidget);

    // Go back inline to health overview, verify Add Pocket CTA opens inline AddPocketSheetContent.
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: _app(FinancialHealthTab(report: _report(), activeRoute: HealthSubRoute.addPocket, onNavigate: (_) {})),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AddPocketSheetContent), findsOneWidget);
    expect(find.byType(ModalHeader), findsNothing);

    // Safe-to-Spend CTA renders inline without bottom sheet header.
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: _app(FinancialHealthTab(report: _report(), activeRoute: HealthSubRoute.safeToSpend, onNavigate: (_) {})),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Total Saldo Riil'), findsOneWidget);
    expect(find.byType(ModalHeader), findsNothing);
  });

  testWidgets('tapping ribbon or orbital highlights segment and swaps hero readout like Laporan Keuangan', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 900 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    HealthOrbitalPainter orbital() =>
        tester.widget<CustomPaint>(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is HealthOrbitalPainter)).painter! as HealthOrbitalPainter;

    await tester.pumpWidget(_app(FinancialHealthTab(report: _report())));
    await tester.pumpAndSettle();

    expect(orbital().selectedIndex, isNull);
    expect(find.text('80'), findsOneWidget);
    expect(find.text('/ 100'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('health_ribbon_commitment')));
    await tester.pumpAndSettle();

    expect(orbital().selectedIndex, 1);
    expect(find.byKey(const ValueKey('health_hero_sel_commitment')), findsOneWidget);
    expect(find.text('90'), findsOneWidget);
    expect(find.text('/ 25'), findsOneWidget);

    // Tap same ribbon bar again -> deselects back to overall score.
    await tester.tap(find.byKey(const ValueKey('health_ribbon_commitment')));
    await tester.pumpAndSettle();
    expect(orbital().selectedIndex, isNull);
    expect(find.text('80'), findsOneWidget);
    expect(find.text('/ 100'), findsOneWidget);

    // Balance split segments dim opposite side and reveal bare description line.
    await tester.tap(find.byKey(const ValueKey('health_balance_left_seg')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('health_balance_split_desc_liquid')), findsOneWidget);
    expect(find.textContaining('Saldo aktif di rekening bank'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('health_balance_right_seg')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('health_balance_split_desc_pocket')), findsOneWidget);
    expect(find.textContaining('Kantong Tabungan & Darurat'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('health_balance_right_seg')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('health_balance_split_desc_pocket')), findsNothing);

    // Direct polar hit-test on HealthOrbitalPainter rings.
    const sz = Size(118, 186);
    expect(HealthOrbitalPainter.hitTestRing(const Offset(12, 93), sz, 4), 0); // dist = 98
    expect(HealthOrbitalPainter.hitTestRing(const Offset(110, 93), sz, 4), isNull);
  });
}
