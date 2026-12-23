import 'package:intl/date_symbol_data_local.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/presentation/widgets/common/fibonanci_splash_gate.dart';
import 'package:flutter/material.dart';
import 'package:drift/native.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets('FiBOnanciApp smoke test & screen navigation', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400 * 2, 900 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final db = AppDatabase(NativeDatabase.memory());
    await db.select(db.wallets).get(); // Trigger table creation & seed
    final repo = DriftFinanceRepository(db);
    await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
    await tester.pumpAndSettle();
    expect(find.byKey(FibonanciSplashGate.dashboardTextKey), findsOneWidget);
    expect(find.text('Hallo David selamat datang kembali!'), findsOneWidget);
    expect(find.text('Safe to Spend'), findsOneWidget);
    expect(find.text('Riwayat Transaksi'), findsOneWidget);
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);

    // Tap circular action button -> opens Speed-Dial FAB (Input Manual, Voice, Foto)
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Input Manual'), findsOneWidget);
    expect(find.text('Voice'), findsOneWidget);
    expect(find.text('Foto'), findsOneWidget);

    // Tap Input Manual -> opens TransactionModal!
    await tester.tap(find.text('Input Manual'));
    await tester.pumpAndSettle();
    expect(find.text('Catat Transaksi'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
    await tester.pumpAndSettle();
    // 2. Tap Tagihan icon on floating bottom dock
    await tester.tap(find.byIcon(Icons.receipt_long_outlined).last);
    await tester.pumpAndSettle();

    // 3. Verify Tagihan screen renders
    expect(find.text('Tagihan & Langganan'), findsOneWidget);

    await db.close();
  });
}
