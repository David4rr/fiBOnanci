import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/presentation/screens/subscription_screen.dart';
import 'package:fibonanci_app/presentation/widgets/subscription_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  group('SubscriptionScreen & SubscriptionCard Tests', () {
    late AppDatabase db;
    late DriftFinanceRepository repo;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftFinanceRepository(db);

      // Add sample subscriptions
      final wallets = await repo.getWallets();
      final categories = await repo.getCategories();
      final walletId = wallets.first.id;
      final catId = categories.first.id;

      await repo.addSubscription(
        title: 'Spotify Family',
        cost: 86900.0,
        dueDay: 15,
        nextDueDate: DateTime(DateTime.now().year, DateTime.now().month, 15),
        walletId: walletId,
        categoryId: catId,
        autoDeduct: true,
      );

      await repo.addSubscription(
        title: 'Netflix Premium 4K',
        cost: 186000.0,
        dueDay: 28,
        nextDueDate: DateTime(DateTime.now().year, DateTime.now().month, 28),
        walletId: walletId,
        categoryId: catId,
        autoDeduct: false,
      );
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets('Renders SubscriptionScreen with summary banner and SubscriptionCard widgets', (tester) async {
      final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
      addTearDown(bloc.close);

      await tester.pumpWidget(
        BlocProvider<FinanceBloc>.value(
          value: bloc,
          child: MaterialApp(
            home: const SubscriptionScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify title & subscriptions
      expect(find.text('Tagihan & Langganan'), findsOneWidget);
      expect(find.text('Spotify Family'), findsOneWidget);
      expect(find.text('Netflix Premium 4K'), findsOneWidget);
      expect(find.byType(SubscriptionCard), findsNWidgets(2));
    });

    testWidgets('Tapping card opens detail modal and marks subscription as paid', (tester) async {
      final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
      addTearDown(bloc.close);

      await tester.pumpWidget(
        BlocProvider<FinanceBloc>.value(
          value: bloc,
          child: MaterialApp(
            home: const SubscriptionScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap on Spotify card to open detail modal
      await tester.tap(find.text('Spotify Family'));
      await tester.pumpAndSettle();

      // Verify modal content & action buttons
      expect(find.text('Rekening Pembayaran'), findsOneWidget);
      expect(find.text('Metode Pembayaran'), findsOneWidget);
      expect(find.text('Tandai Sudah Lunas Bulan Ini'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
      expect(find.text('Hapus'), findsOneWidget);

      // Tap Tandai Sudah Lunas Bulan Ini
      await tester.ensureVisible(find.text('Tandai Sudah Lunas Bulan Ini'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tandai Sudah Lunas Bulan Ini'));
      await tester.pumpAndSettle();

      // Spotify Family is now paid
      expect(find.text('LUNAS BULAN INI'), findsOneWidget);
    });

    testWidgets('Hides completed/lunas installments from default SubscriptionScreen view', (tester) async {
      final wallets = await repo.getWallets();
      final categories = await repo.getCategories();
      await repo.addSubscription(
        title: 'Cicilan Laptop Lunas',
        cost: 1500000,
        dueDay: 10,
        walletId: wallets.first.id,
        categoryId: categories.first.id,
        nextDueDate: DateTime.now().add(const Duration(days: 5)),
        isInstallment: true,
        totalCycles: 12,
      );
      await (db.update(db.subscriptions)..where((t) => t.title.equals('Cicilan Laptop Lunas'))).write(
        const SubscriptionsCompanion(paidCycles: Value(12), status: Value('completed')),
      );

      final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
      addTearDown(bloc.close);

      await tester.pumpWidget(
        BlocProvider<FinanceBloc>.value(
          value: bloc,
          child: const MaterialApp(home: SubscriptionScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cicilan Laptop Lunas'), findsNothing);
      expect(find.text('Spotify Family'), findsOneWidget);
    });

  });
}
