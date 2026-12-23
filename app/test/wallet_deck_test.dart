import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/main.dart';
import 'package:fibonanci_app/presentation/widgets/bottom_nav_dock.dart';
import 'package:fibonanci_app/presentation/screens/wallet_detail_screen.dart';
import 'package:fibonanci_app/presentation/widgets/common/fibonanci_splash_gate.dart';
import 'package:fibonanci_app/presentation/widgets/trend_spline_chart.dart';
import 'package:fibonanci_app/presentation/widgets/wallet_card_deck.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets('Tapping Card 2 on Dashboard switches to Wallets tab without hiding bottom nav bar', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400 * 2, 900 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final db = AppDatabase(NativeDatabase.memory());
    await db.select(db.wallets).get();
    final repo = DriftFinanceRepository(db);

    await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
    await tester.pumpAndSettle();

    // Verify Home tab initially active
    expect(find.byKey(FibonanciSplashGate.dashboardTextKey), findsOneWidget);
    expect(find.text('Hallo David selamat datang kembali!'), findsOneWidget);
    expect(find.text('Total Kekayaan'), findsOneWidget);

    // Tap Card 2 (Total Kekayaan) on Dashboard
    await tester.tap(find.text('Total Kekayaan'));
    await tester.pumpAndSettle();

    // Verify switched to Wallets tab!
    expect(find.text('Rekening & Dompet'), findsOneWidget);
    expect(find.text('TOTAL SALDO RIIL'), findsOneWidget);
    expect(find.text('Tren Arus Kas (Semua Rekening)'), findsOneWidget);

    // Verify a little gap between Tren Arus Kas chart and WalletCardDeck
    final chartFinder = find.byType(TrendSplineChart);
    final deckFinder = find.byType(WalletCardDeck);
    expect(chartFinder, findsOneWidget);
    expect(deckFinder, findsOneWidget);
    final chartBottom = tester.getBottomLeft(chartFinder).dy;
    final deckTop = tester.getTopLeft(deckFinder).dy;
    expect(deckTop - chartBottom, greaterThanOrEqualTo(14.0));
    // Verify bottom nav bar is STILL VISIBLE and present!
    expect(find.byType(BottomNavDock), findsOneWidget);
    expect(find.text('Wallets'), findsOneWidget);

    await db.close();
  });

  testWidgets('Test WalletCardDeck select shows chart and transaction history per wallet', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400 * 2, 900 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final db = AppDatabase(NativeDatabase.memory());
    await db.select(db.wallets).get();
    final repo = DriftFinanceRepository(db);

    await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
    await tester.pumpAndSettle();

    // 1. Navigate to Wallets tab
    await tester.tap(find.byIcon(Icons.account_balance_wallet_outlined).last);
    await tester.pumpAndSettle();

    expect(find.text('Rekening & Dompet'), findsOneWidget);
    expect(find.text('TOTAL SALDO RIIL'), findsOneWidget);
    expect(find.text('Tren Arus Kas (Semua Rekening)'), findsOneWidget);

    // 2. Initial state: BCA Utama is visible in stacked cards
    final bcaFinder = find.text('BCA Utama');
    expect(bcaFinder, findsOneWidget);

    // 3. First Tap: Expands BCA card in the deck (revealing full physical ATM layout with chip/balance)
    await tester.tap(bcaFinder);
    await tester.pumpAndSettle();

    // Verify: BCA card is expanded in deck (showing full ATM layout with chip/balance)
    expect(find.text('Saldo Tersedia'), findsWidgets);
    // 4. Second Tap on expanded BCA card: Opens rich detail bottom sheet modal with Hero transition
    await tester.tap(bcaFinder);
    await tester.pumpAndSettle();

    expect(find.byType(WalletDetailScreen), findsOneWidget);
    expect(find.text('Detail Rekening'), findsOneWidget);
    expect(find.text('Tren Mutasi BCA Utama'), findsOneWidget);
    expect(find.text('Masuk'), findsWidgets);
    expect(find.text('Keluar'), findsWidgets);
    expect(find.text('Riwayat Transaksi'), findsOneWidget);
    expect(find.text('Ubah Saldo'), findsOneWidget);
    expect(find.text('Catat Transaksi'), findsOneWidget);

    // 5. Tap 'Ubah Saldo' -> opens edit balance modal
    await tester.tap(find.text('Ubah Saldo'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Penyesuaian Saldo: BCA Utama'), findsOneWidget);
    expect(find.text('Perbarui Saldo'), findsOneWidget);

    // 6. Submit update
    await tester.tap(find.text('Perbarui Saldo'));
    await tester.pumpAndSettle();

    // Edit modal dismissed, returning to detail modal
    expect(find.textContaining('Penyesuaian Saldo: BCA Utama'), findsNothing);
    expect(find.text('Detail Rekening'), findsOneWidget);

    // 7. Dismiss detail modal by tapping dismiss button
    await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
    await tester.pumpAndSettle();

    // Expanded details collapsed
    expect(find.text('Tren Mutasi BCA Utama'), findsNothing);
    expect(find.text('Catat Transaksi'), findsNothing);
    // Card itself is still there in resting deck
    expect(find.text('BCA Utama'), findsOneWidget);
    await db.close();
  });

  testWidgets('Tapping + button on Rekening Utama directly opens AddWalletModal without options sheet', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400 * 2, 900 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final db = AppDatabase(NativeDatabase.memory());
    await db.select(db.wallets).get();
    final repo = DriftFinanceRepository(db);

    await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
    await tester.pumpAndSettle();

    // Navigate to Wallets tab
    await tester.tap(find.byIcon(Icons.account_balance_wallet_outlined).last);
    await tester.pumpAndSettle();

    expect(find.text('Rekening & Dompet'), findsOneWidget);

    // Tap "+" center action button on bottom nav dock
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    // Directly opens Tambah Rekening Baru (AddWalletModal) without intermediate options sheet!
    expect(find.text('Tambah Rekening Baru'), findsOneWidget);
    expect(find.textContaining('Nama Rekening'), findsOneWidget);
    expect(find.text('Kantong Tabungan Baru'), findsNothing);

    await db.close();
  });
}
