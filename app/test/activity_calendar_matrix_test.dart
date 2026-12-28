import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/presentation/screens/expense_history_screen.dart';
import 'package:fibonanci_app/presentation/widgets/calendar/activity_calendar_matrix.dart';
import 'package:fibonanci_app/presentation/widgets/calendar/streak_github_heatmap.dart';
import 'package:fibonanci_app/presentation/widgets/calendar/streak_sculpted_flame.dart';

void main() {
  setUpAll(() {
    initializeDateFormatting('id_ID', null);
  });

  group('ActivityCalendarMatrix & Heatmap Widget Tests', () {
    final refDay = DateTime(2026, 12, 27);
    final testWallets = [
      WalletEntry(
        id: 'w1', name: 'BCA Utama', type: 'bank', currency: 'IDR',
        balance: 5000000.0, colorHex: '#10B981', iconName: 'wallet',
        createdAt: refDay, updatedAt: refDay, isSynced: false, isDeleted: false,
      ),
    ];

    final testTxs = [
      TransactionEntry(
        id: 'tx1', profileId: 'p1', walletId: 'w1', categoryId: 'c1',
        amount: 2500000, type: 'income', notes: 'Gaji Freelance', source: 'manual',
        transactionDate: DateTime(2026, 12, 15, 10, 0),
        createdAt: refDay, updatedAt: refDay, isSynced: false, isDeleted: false,
      ),
      TransactionEntry(
        id: 'tx2', profileId: 'p1', walletId: 'w1', categoryId: 'c2',
        amount: 75000, type: 'expense', notes: 'Makan Siang', source: 'manual',
        transactionDate: DateTime(2026, 12, 15, 12, 30),
        createdAt: refDay, updatedAt: refDay, isSynced: false, isDeleted: false,
      ),
    ];

    testWidgets('renders Duolingo hero, 7-day strip, 14-week GitHub heatmap, and switches to month grid', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActivityCalendarMatrix(
              allTransactions: testTxs,
              wallets: testWallets,
              dailySafePace: 150000,
              referenceDate: refDay,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(StreakSculptedFlame), findsNWidgets(8)); // 1 hero + 7 week strip
      expect(find.byType(StreakGithubHeatmap), findsOneWidget);
      expect(find.text('Peta Hemat Harian'), findsOneWidget);
      expect(find.text('Rekor terbaik'), findsOneWidget);
      expect(find.text('Lewat'), findsOneWidget);
      expect(find.text('Mepet'), findsOneWidget);

      // Switch to optional monthly calendar drilldown
      await tester.tap(find.byKey(const Key('streak_switch_month_view')));
      await tester.pumpAndSettle();

      expect(find.text('SEN'), findsOneWidget);
      expect(find.text('MIN'), findsOneWidget);
      expect(find.text('75k'), findsOneWidget);

      // Switch back to 14-week heatmap
      await tester.tap(find.byKey(const Key('streak_switch_heatmap_view')));
      await tester.pumpAndSettle();
      expect(find.byType(StreakGithubHeatmap), findsOneWidget);
    });

    testWidgets('tapping a heatmap tile updates cardless day peek and opens transaction', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      TransactionEntry? managedTx;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActivityCalendarMatrix(
              allTransactions: testTxs,
              wallets: testWallets,
              dailySafePace: 150000,
              referenceDate: refDay,
              onManageTransaction: (tx) => managedTx = tx,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final cell = find.byKey(const Key('streak_heatmap_cell_2026-12-15'));
      await tester.ensureVisible(cell);
      await tester.tap(cell);
      await tester.pumpAndSettle();

      expect(find.text('Gaji Freelance'), findsOneWidget);
      expect(find.text('Makan Siang'), findsOneWidget);

      await tester.ensureVisible(find.text('Gaji Freelance'));
      await tester.tap(find.text('Gaji Freelance'));
      await tester.pumpAndSettle();
      expect(managedTx?.id, equals('tx1'));
    });

    testWidgets('ExpenseHistoryScreen toggles view between card deck and activity matrix', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExpenseHistoryScreen(
              allTransactions: testTxs,
              wallets: testWallets,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Riwayat\nTransaksi'), findsOneWidget);
      expect(find.byType(ActivityCalendarMatrix), findsNothing);

      final toggleBtn = find.byKey(const Key('expense_history_toggle_calendar_button'));
      await tester.tap(toggleBtn);
      await tester.pumpAndSettle();

      expect(find.text('Aktivitas\nKeuangan'), findsOneWidget);
      expect(find.byType(ActivityCalendarMatrix), findsOneWidget);

      await tester.tap(toggleBtn);
      await tester.pumpAndSettle();

      expect(find.text('Riwayat\nTransaksi'), findsOneWidget);
      expect(find.byType(ActivityCalendarMatrix), findsNothing);
    });
  });
}
