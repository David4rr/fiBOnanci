import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/domain/services/calendar/streak_heatmap_builder.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/theme/app_colors.dart';
import 'package:fibonanci_app/presentation/widgets/calendar/activity_calendar_matrix.dart';

TransactionEntry _tx(String id, String walletId, DateTime d, double amt, {String type = 'expense'}) => TransactionEntry(
  id: id, profileId: 'p1', walletId: walletId, categoryId: 'c1', amount: amt, type: type,
  notes: 'Item $id', source: 'manual', transactionDate: d,
  createdAt: d, updatedAt: d, isSynced: false, isDeleted: false,
);

WalletEntry _wallet(String id) => WalletEntry(
  id: id, name: 'BCA', type: 'bank', currency: 'IDR', balance: 3000000,
  colorHex: '#10B981', iconName: 'wallet',
  createdAt: DateTime(2026, 9, 1), updatedAt: DateTime(2026, 9, 1), isSynced: false, isDeleted: false,
);

Widget _wrap(Widget child, {Brightness brightness = Brightness.dark}) {
  AppColors.updateBrightness(brightness);
  return MaterialApp(
    locale: const Locale('id'),
    theme: ThemeData(brightness: brightness),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID', null));
  tearDown(() => AppColors.updateBrightness(Brightness.dark));

  group('StreakHeatmapBuilder pure domain tests', () {
    test('builds 98 days aligned to Sunday, marks mid-week future days, and maps all tiers accurately', () {
      final wed = DateTime(2026, 12, 23);
      final txs = [
        _tx('t1', 'w1', DateTime(2026, 12, 18, 12), 40000),   // 40% -> light
        _tx('t2', 'w1', DateTime(2026, 12, 19, 12), 60000),   // 60% -> moderate
        _tx('t3', 'w1', DateTime(2026, 12, 20, 12), 95000),   // 95% -> tight
        _tx('t4', 'w1', DateTime(2026, 12, 21, 12), 140000),  // 140% -> overQuota
        _tx('t5', 'w1', DateTime(2026, 12, 22, 12), 0, type: 'income'), // no spend
      ];
      final report = StreakHeatmapBuilder.build(
        transactions: txs, dailySafePace: 100000, trackingStartDate: DateTime(2026, 12, 18), referenceDate: wed,
      );

      expect(report.days.length, 98);
      expect(report.endDate, DateTime(2026, 12, 27));
      expect(report.dayAt(DateTime(2026, 12, 17))!.tier, HeatmapTier.preTracking);
      expect(report.dayAt(DateTime(2026, 12, 18))!.tier, HeatmapTier.light);
      expect(report.dayAt(DateTime(2026, 12, 19))!.tier, HeatmapTier.moderate);
      expect(report.dayAt(DateTime(2026, 12, 20))!.tier, HeatmapTier.tight);
      expect(report.dayAt(DateTime(2026, 12, 21))!.tier, HeatmapTier.overQuota);
      expect(report.dayAt(DateTime(2026, 12, 22))!.tier, HeatmapTier.noSpend);
      expect(report.dayAt(DateTime(2026, 12, 24))!.tier, HeatmapTier.future);
      expect(report.currentStreak, 1); // Dec 22 completed; Dec 21 broke
      expect(report.longestStreak, 3); // Dec 18, 19, 20
      expect(report.monthMarks.any((m) => m.month == 12), isTrue);
    });

    test('honors zero phantom +1 on day 1, snapshots, wallet isolation, and instant reset on today overspend', () {
      final today = DateTime(2026, 12, 27);
      final day1 = StreakHeatmapBuilder.build(
        transactions: const [], dailySafePace: 120000, trackingStartDate: today, referenceDate: today,
      );
      expect(day1.isFirstDayEmpty, isTrue);
      expect(day1.currentStreak, 0);
      expect(day1.longestStreak, 0);

      final txs = [
        _tx('snap', 'w_op', DateTime(2026, 12, 25, 10), 130000),
        _tx('vault', 'w_vault', DateTime(2026, 12, 26, 10), 500000),
      ];
      final snaps = {DateTime(2026, 12, 25): 150000.0, DateTime(2026, 12, 26): 100000.0, DateTime(2026, 12, 27): 100000.0};
      final active = StreakHeatmapBuilder.build(
        transactions: txs, dailySafePace: 100000, operationalWalletIds: const {'w_op'},
        dailyPaceSnapshots: snaps, trackingStartDate: DateTime(2026, 12, 24), referenceDate: today,
      );
      expect(active.currentStreak, 3); // Dec 24, 25, 26
      expect(active.dayAt(DateTime(2026, 12, 25))!.tier, HeatmapTier.tight);
      expect(active.dayAt(DateTime(2026, 12, 26))!.tier, HeatmapTier.noSpend);

      final broken = StreakHeatmapBuilder.build(
        transactions: [...txs, _tx('over', 'w_op', DateTime(2026, 12, 27, 15), 145000)],
        dailySafePace: 100000, operationalWalletIds: const {'w_op'},
        dailyPaceSnapshots: snaps, trackingStartDate: DateTime(2026, 12, 24), referenceDate: today,
      );
      expect(broken.isTodayBroken, isTrue);
      expect(broken.currentStreak, 0);
    });
  });

  group('Streak Heatmap responsive & state UI tests', () {
    testWidgets('renders broken/reset state on 320px narrow screen and Light Soft Sage with zero overflow', (tester) async {
      tester.view.physicalSize = const Size(320 * 2, 800 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final today = DateTime(2026, 12, 27);
      final txs = [_tx('over', 'w1', DateTime(2026, 12, 27, 18), 198000)];
      await tester.pumpWidget(_wrap(
        ActivityCalendarMatrix(allTransactions: txs, wallets: [_wallet('w1')], dailySafePace: 145000, trackingStartDate: DateTime(2026, 12, 20), referenceDate: today),
        brightness: Brightness.light,
      ));
      await tester.pumpAndSettle();

      expect(find.text('0'), findsOneWidget);
      expect(find.textContaining('padam'), findsOneWidget);
      expect(find.textContaining('Lewat · besok nyalakan ulang'), findsOneWidget);
    });

    testWidgets('renders honest first-day empty state without phantom +1', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final today = DateTime(2026, 12, 27);
      await tester.pumpWidget(_wrap(
        ActivityCalendarMatrix(allTransactions: const [], wallets: [_wallet('w1')], dailySafePace: 120000, trackingStartDate: today, referenceDate: today),
      ));
      await tester.pumpAndSettle();

      expect(find.text('belum menyala · kunci 23:59'), findsOneWidget);
      expect(find.text('Belum ada transaksi hari ini.'), findsOneWidget);
      expect(find.text('Hari ke-1 berjalan'), findsOneWidget);
    });
  });
}
