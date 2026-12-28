import 'package:drift/native.dart';
import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/screens/expense_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID', null));

  testWidgets('ExpenseHistoryAppBar income/expense totals dynamically follow the active day tab', (tester) async {
    tester.view.physicalSize = const Size(400 * 2, 900 * 2);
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
    final w = bloc.state.wallets.first;
    final expCat = bloc.state.categories.firstWhere((c) => c.type == 'expense' && c.id != '11111111-1111-4111-8111-111111111111');
    final incCat = bloc.state.categories.firstWhere((c) => c.type == 'income');
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    final today = DateTime(now.year, now.month, now.day, 12);
    final prevDay = DateTime(yesterday.year, yesterday.month, yesterday.day, 12);

    bloc.add(AddTransactionEvent(walletId: w.id, categoryId: expCat.id, amount: 45000, type: 'expense', transactionDate: today, notes: 'Hari ini'));
    bloc.add(AddTransactionEvent(walletId: w.id, categoryId: incCat.id, amount: 250000, type: 'income', transactionDate: prevDay, notes: 'Kemarin'));
    await bloc.stream.firstWhere((s) => s.transactions.length >= 2);

    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ExpenseHistoryScreen(
              allTransactions: bloc.state.transactions,
              wallets: bloc.state.wallets,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Default active tab is today (latest day): +Rp 0 / -Rp 45.000 (not cumulative across both days).
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_in'))).data, '+Rp 0');
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_out'))).data, '-Rp 45.000');

    // Switch to yesterday tab -> totals update dynamically to +Rp 250.000 / -Rp 0.
    await tester.tap(find.text('Kemarin'));
    await tester.pumpAndSettle();

    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_in'))).data, '+Rp 250.000');
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_out'))).data, '-Rp 0');
  });

  testWidgets('empty day tab shows monthly income and expense totals with month label', (tester) async {
    tester.view.physicalSize = const Size(400 * 2, 900 * 2);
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
    final w = bloc.state.wallets.first;
    final expCat = bloc.state.categories.firstWhere((c) => c.type == 'expense' && c.id != '11111111-1111-4111-8111-111111111111');
    final incCat = bloc.state.categories.firstWhere((c) => c.type == 'income');
    final now = DateTime.now();
    // Transactions on day 1 of the current month only (empty today unless today is day 1; pick day 2 when today is day 1).
    final activeDay = now.day == 1 ? 2 : 1;
    final txDate = DateTime(now.year, now.month, activeDay, 12);
    final prevMonthDate = DateTime(now.year, now.month - 1, 15, 12);

    bloc.add(AddTransactionEvent(walletId: w.id, categoryId: incCat.id, amount: 500000, type: 'income', transactionDate: txDate, notes: 'Gaji'));
    bloc.add(AddTransactionEvent(walletId: w.id, categoryId: expCat.id, amount: 120000, type: 'expense', transactionDate: txDate, notes: 'Makan'));
    bloc.add(AddTransactionEvent(walletId: w.id, categoryId: expCat.id, amount: 999000, type: 'expense', transactionDate: prevMonthDate, notes: 'Bulan lalu'));
    await bloc.stream.firstWhere((s) => s.transactions.length >= 3);

    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ExpenseHistoryScreen(
              allTransactions: bloc.state.transactions,
              wallets: bloc.state.wallets,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Default tab is today (empty) -> shows current month's totals ONLY (excludes prevMonthDate).
    final expectedMonthLabel = DateFormat('MMM yyyy', 'id_ID').format(DateTime(now.year, now.month));
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_in'))).data, '+Rp 500.000');
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_out'))).data, '-Rp 120.000');
    expect(find.text(expectedMonthLabel), findsOneWidget);
  });
}
