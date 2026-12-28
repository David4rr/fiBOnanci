import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/core/services/streak_window_resolver.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/domain/services/cashflow_calendar_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingRepo extends DriftFinanceRepository {
  int rangeCalls = 0;
  _CountingRepo(super.db);

  @override
  Future<List<TransactionEntry>> getTransactionsInRange({
    String? profileId,
    required DateTime startInclusive,
    required DateTime endExclusive,
    String? walletId,
  }) {
    rangeCalls++;
    return super.getTransactionsInRange(
      profileId: profileId,
      startInclusive: startInclusive,
      endExclusive: endExclusive,
      walletId: walletId,
    );
  }
}

void main() {
  late AppDatabase db;
  late DriftFinanceRepository repo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftFinanceRepository(db);
    await db.getProfiles();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedWalletAndCategory({String profileId = 'default_profile_1', String walletId = 'w1', String walletId2 = 'w2'}) async {
    final now = DateTime.now().toUtc();
    for (final id in [walletId, walletId2]) {
      await db.into(db.wallets).insert(
            WalletsCompanion.insert(
              id: id,
              name: 'Wallet $id',
              type: 'bank',
              colorHex: const drift.Value('#FFFFFF'),
              iconName: const drift.Value('account_balance'),
              balance: const drift.Value(1000000.0),
              profileId: drift.Value(profileId),
              createdAt: now,
              updatedAt: now,
            ),
            mode: drift.InsertMode.insertOrIgnore,
          );
    }
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            id: 'cat_exp',
            name: 'Makan',
            type: 'expense',
            iconName: const drift.Value('restaurant'),
            colorHex: const drift.Value('#FFFFFF'),
            createdAt: now,
            updatedAt: now,
          ),
          mode: drift.InsertMode.insertOrIgnore,
        );
  }

  test('creates all composite and partial performance indexes and uses profile/date index', () async {
    expect(db.schemaVersion, 11);
    final rows = await db.customSelect("SELECT name FROM sqlite_master WHERE type='index'").get();
    final names = rows.map((r) => r.data['name'] as String).toSet();
    for (final expected in [
      'idx_transactions_profile_deleted_date',
      'idx_transactions_wallet_deleted_date',
      'idx_transactions_dest_wallet_deleted_date',
      'idx_transactions_external_ref',
      'idx_receivables_tx_deleted',
      'idx_receivables_profile_deleted',
    ]) {
      expect(names, contains(expected));
    }

    final plan = await db.customSelect(
      'EXPLAIN QUERY PLAN SELECT * FROM transactions '
      'WHERE profile_id = ? AND is_deleted = 0 AND transaction_date >= ? '
      'ORDER BY transaction_date DESC',
      variables: [drift.Variable.withString('default_profile_1'), drift.Variable.withInt(0)],
    ).get();
    final detail = plan.map((r) => r.data['detail'].toString()).join(' | ');
    expect(detail, contains('idx_transactions_profile_deleted_date'));
  });

  test('getTransactionsInRange handles bounds, reversed range, wallet source/dest, soft-delete, and profile isolation', () async {
    await seedWalletAndCategory();
    final now = DateTime.now().toUtc();
    await db.into(db.profiles).insert(ProfilesCompanion.insert(
      id: 'p_other', username: const drift.Value('other'), fullName: const drift.Value('Other'), createdAt: now, updatedAt: now, isActive: const drift.Value(false),
    ));
    await seedWalletAndCategory(profileId: 'p_other', walletId: 'w_other', walletId2: 'w_other2');

    final tStart = DateTime.utc(2026, 6, 1, 0, 0);
    final tMid = DateTime.utc(2026, 6, 15, 12, 0);
    final tEnd = DateTime.utc(2026, 7, 1, 0, 0);

    await db.batch((b) {
      b.insert(db.transactions, TransactionsCompanion.insert(
        id: 'in_start', walletId: 'w1', categoryId: 'cat_exp', amount: 10000, type: 'expense',
        profileId: const drift.Value('default_profile_1'), transactionDate: tStart, createdAt: now, updatedAt: now,
      ));
      b.insert(db.transactions, TransactionsCompanion.insert(
        id: 'in_transfer_dest', walletId: 'w2', destinationWalletId: const drift.Value('w1'),
        categoryId: 'cat_exp', amount: 20000, type: 'transfer',
        profileId: const drift.Value('default_profile_1'), transactionDate: tMid, createdAt: now, updatedAt: now,
      ));
      b.insert(db.transactions, TransactionsCompanion.insert(
        id: 'out_end', walletId: 'w1', categoryId: 'cat_exp', amount: 30000, type: 'expense',
        profileId: const drift.Value('default_profile_1'), transactionDate: tEnd, createdAt: now, updatedAt: now,
      ));
      b.insert(db.transactions, TransactionsCompanion.insert(
        id: 'deleted_mid', walletId: 'w1', categoryId: 'cat_exp', amount: 40000, type: 'expense',
        profileId: const drift.Value('default_profile_1'), transactionDate: tMid,
        isDeleted: const drift.Value(true), createdAt: now, updatedAt: now,
      ));
      b.insert(db.transactions, TransactionsCompanion.insert(
        id: 'other_profile', walletId: 'w_other', categoryId: 'cat_exp', amount: 50000, type: 'expense',
        profileId: const drift.Value('p_other'), transactionDate: tMid, createdAt: now, updatedAt: now,
      ));
    });

    expect(await repo.getTransactionsInRange(profileId: 'default_profile_1', startInclusive: tEnd, endExclusive: tStart), isEmpty);
    final rows = await repo.getTransactionsInRange(profileId: 'default_profile_1', startInclusive: tStart, endExclusive: tEnd, walletId: 'w1');
    expect(rows.map((e) => e.id).toList(), ['in_transfer_dest', 'in_start']);
  });

  test('getTransactionsForPocket matches all 5 exact prefixes and excludes other pockets', () async {
    await seedWalletAndCategory();
    final now = DateTime.now().toUtc();
    final refs = {
      'r1': 'pocket_in_pk1',
      'r2': 'pocket_out_pk1',
      'r3': 'pocket_close_pk1',
      'r4': 'pocket_deposit_pk1',
      'r5': 'pocket_pk1',
      'other': 'pocket_in_pk10',
    };
    await db.batch((b) {
      refs.forEach((id, ref) {
        b.insert(db.transactions, TransactionsCompanion.insert(
          id: id, walletId: 'w1', categoryId: 'cat_exp', amount: 5000, type: 'transfer',
          externalRef: drift.Value(ref), profileId: const drift.Value('default_profile_1'),
          transactionDate: now, createdAt: now, updatedAt: now,
        ));
      });
    });

    final pk1 = await repo.getTransactionsForPocket(profileId: 'default_profile_1', pocketId: 'pk1');
    expect(pk1.map((e) => e.id).toSet(), {'r1', 'r2', 'r3', 'r4', 'r5'});
  });

  test('getTransactionsPage paginates cleanly and rejects non-positive limit', () async {
    await seedWalletAndCategory();
    final now = DateTime.now().toUtc();
    await db.batch((b) {
      for (var i = 0; i < 5; i++) {
        b.insert(db.transactions, TransactionsCompanion.insert(
          id: 'pg_$i', walletId: 'w1', categoryId: 'cat_exp', amount: 1000, type: 'expense',
          profileId: const drift.Value('default_profile_1'),
          transactionDate: now.subtract(Duration(minutes: i)), createdAt: now, updatedAt: now,
        ));
      }
    });

    await expectLater(repo.getTransactionsPage(limit: 0), throwsArgumentError);
    await expectLater(repo.getTransactionsForWallet(walletId: 'w1', limit: -1), throwsArgumentError);
    final p1 = await repo.getTransactionsPage(profileId: 'default_profile_1', limit: 2);
    final p2 = await repo.getTransactionsPage(profileId: 'default_profile_1', beforeDate: p1.last.transactionDate, limit: 2);
    final p3 = await repo.getTransactionsPage(profileId: 'default_profile_1', beforeDate: p2.last.transactionDate, limit: 2);
    expect([...p1, ...p2, ...p3].map((e) => e.id).toList(), ['pg_0', 'pg_1', 'pg_2', 'pg_3', 'pg_4']);
    expect(await repo.countActiveTransactions(profileId: 'default_profile_1'), 5);
  });

  test('FinanceBloc loads rolling 120-day window while reporting exact totalTransactionCount and hasOlderTransactions', () async {
    await seedWalletAndCategory();
    final now = DateTime.now().toUtc();
    await db.batch((b) {
      b.insert(db.transactions, TransactionsCompanion.insert(
        id: 'old_tx', walletId: 'w1', categoryId: 'cat_exp', amount: 15000, type: 'expense',
        profileId: const drift.Value('default_profile_1'),
        transactionDate: now.subtract(const Duration(days: 220)), createdAt: now, updatedAt: now,
      ));
      b.insert(db.transactions, TransactionsCompanion.insert(
        id: 'recent_tx', walletId: 'w1', categoryId: 'cat_exp', amount: 25000, type: 'expense',
        profileId: const drift.Value('default_profile_1'),
        transactionDate: now.subtract(const Duration(days: 2)), createdAt: now, updatedAt: now,
      ));
    });

    final bloc = FinanceBloc(repository: repo);
    addTearDown(bloc.close);
    bloc.add(const LoadFinanceData());
    await expectLater(
      bloc.stream,
      emitsThrough(predicate<FinanceState>((s) => s.status == FinanceStatus.success)),
    );

    expect(bloc.state.transactions.map((e) => e.id).toList(), ['recent_tx']);
    expect(bloc.state.totalTransactionCount, 2);
    expect(bloc.state.hasOlderTransactions, isTrue);
    expect(bloc.state.transactionsWindowStart, isNotNull);
  });

  test('StreakWindowResolver preserves 250-day streak past 120-day window and skips extra queries when broken early', () async {
    await seedWalletAndCategory();
    final countingRepo = _CountingRepo(db);
    final nowLocal = DateTime.now();
    final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    final trackingStart = DateTime(today.year, today.month, today.day - 300);
    final breakDay = DateTime(today.year, today.month, today.day - 250, 10, 0).toUtc();
    final windowStart = FinanceBloc.computeWindowStart(referenceDate: today);
    const safePace = 10000.0;

    await db.batch((b) {
      b.insert(db.transactions, TransactionsCompanion.insert(
        id: 'old_break', walletId: 'w1', categoryId: 'cat_exp', amount: 50000, type: 'expense',
        profileId: const drift.Value('default_profile_1'),
        transactionDate: breakDay, createdAt: breakDay, updatedAt: breakDay,
      ));
      b.insert(db.transactions, TransactionsCompanion.insert(
        id: 'today_small', walletId: 'w1', categoryId: 'cat_exp', amount: 5000, type: 'expense',
        profileId: const drift.Value('default_profile_1'),
        transactionDate: DateTime(today.year, today.month, today.day, 9, 0).toUtc(),
        createdAt: today.toUtc(), updatedAt: today.toUtc(),
      ));
    });

    final allRows = await repo.getTransactions(profileId: 'default_profile_1', limit: null);
    final expectedExact = CashflowCalendarService.calculateCurrentStreak(
      transactions: allRows,
      dailySafePace: safePace,
      includeToday: true,
      referenceDate: today,
      trackingStartDate: trackingStart,
    );
    expect(expectedExact, 250);

    final windowRows = await repo.getTransactionsSince(profileId: 'default_profile_1', startInclusive: windowStart);
    final resolved = await StreakWindowResolver.resolveCurrentStreak(
      repository: countingRepo,
      profileId: 'default_profile_1',
      initialTransactions: windowRows,
      receivables: const [],
      dailySafePace: safePace,
      includeToday: true,
      windowStart: windowStart,
      hasOlderTransactions: true,
      trackingStartDate: trackingStart,
      referenceDate: today,
    );
    expect(resolved, 250);
    expect(countingRepo.rangeCalls, greaterThan(0));

    // Empty 120-day window + null trackingStartDate still finds the old break day at today - 250.
    final resolvedNoStart = await StreakWindowResolver.resolveCurrentStreak(
      repository: countingRepo,
      profileId: 'default_profile_1',
      initialTransactions: const [],
      receivables: const [],
      dailySafePace: safePace,
      includeToday: true,
      windowStart: windowStart,
      hasOlderTransactions: true,
      trackingStartDate: null,
      referenceDate: today,
    );
    expect(resolvedNoStart, 250);

    // Recent over-pace expense breaks streak at day 0 with zero extra SQLite range queries.
    countingRepo.rangeCalls = 0;
    await db.into(db.transactions).insert(TransactionsCompanion.insert(
      id: 'recent_break', walletId: 'w1', categoryId: 'cat_exp', amount: 50000, type: 'expense',
      profileId: const drift.Value('default_profile_1'),
      transactionDate: DateTime(today.year, today.month, today.day, 12, 0).toUtc(),
      createdAt: today.toUtc(), updatedAt: today.toUtc(),
    ));
    final brokenWindow = await repo.getTransactionsSince(profileId: 'default_profile_1', startInclusive: windowStart);
    final resolvedBroken = await StreakWindowResolver.resolveCurrentStreak(
      repository: countingRepo,
      profileId: 'default_profile_1',
      initialTransactions: brokenWindow,
      receivables: const [],
      dailySafePace: safePace,
      windowStart: windowStart,
      hasOlderTransactions: true,
      trackingStartDate: trackingStart,
      referenceDate: today,
    );
    expect(resolvedBroken, 0);
    expect(countingRepo.rangeCalls, 0);
  });

  test('FinanceBloc emits exact 249-day completed resolvedCurrentStreak while keeping RAM windowed', () async {
    await seedWalletAndCategory();
    final nowLocal = DateTime.now();
    final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    final profileStart = DateTime(today.year, today.month, today.day - 300).toUtc();
    await db.update(db.profiles).write(ProfilesCompanion(createdAt: drift.Value(profileStart)));
    final breakDay = DateTime(today.year, today.month, today.day - 250, 10, 0).toUtc();
    // Must exceed max possible dailySafePace (= full operational balance on last day of cycle).
    await db.into(db.transactions).insert(TransactionsCompanion.insert(
      id: 'old_big', walletId: 'w1', categoryId: 'cat_exp', amount: 20000000, type: 'expense',
      profileId: const drift.Value('default_profile_1'),
      transactionDate: breakDay, createdAt: breakDay, updatedAt: breakDay,
    ));

    final bloc = FinanceBloc(repository: repo);
    addTearDown(bloc.close);
    bloc.add(const LoadFinanceData());
    // Completed days strictly between breakDay (today - 250) and today (excluded until midnight) = 249.
    await expectLater(
      bloc.stream,
      emitsThrough(predicate<FinanceState>((s) => s.resolvedCurrentStreak == 249)),
    );
    expect(bloc.state.transactions, isEmpty);
    expect(bloc.state.totalTransactionCount, 1);
  });
}
