import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/core/storage/profile_preferences_storage.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/domain/services/pocket_surplus_sweep_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late PocketEntry basePocket;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    final now = DateTime(2026, 12, 4);
    await db.createPocket(
      PocketsCompanion.insert(
        id: 'p_tpl',
        profileId: const Value('default_profile_1'),
        name: 'Template',
        targetAmount: const Value(1000000),
        currentAmount: const Value(0),
        autoSweepSurplus: const Value(true),
        createdAt: now,
        updatedAt: now,
      ),
    );
    basePocket = (await db.select(db.pockets).get()).first;
  });

  tearDown(() async {
    await db.close();
  });

  test('returns empty for zero, negative, NaN, Infinity, or no eligible pockets', () {
    expect(PocketSurplusSweepService.calculateSweep(leftoverSurplus: 0, pockets: [basePocket]), isEmpty);
    expect(PocketSurplusSweepService.calculateSweep(leftoverSurplus: -5000, pockets: [basePocket]), isEmpty);
    expect(PocketSurplusSweepService.calculateSweep(leftoverSurplus: double.nan, pockets: [basePocket]), isEmpty);
    expect(PocketSurplusSweepService.calculateSweep(leftoverSurplus: double.infinity, pockets: [basePocket]), isEmpty);

    final disabled = basePocket.copyWith(id: 'p_off', autoSweepSurplus: false);
    final deleted = basePocket.copyWith(id: 'p_del', isDeleted: true);
    final completed = basePocket.copyWith(id: 'p_done', currentAmount: 1000000);
    expect(
      PocketSurplusSweepService.calculateSweep(
        leftoverSurplus: 50000,
        pockets: [disabled, deleted, completed],
      ),
      isEmpty,
    );
  });

  test('splits surplus equally with deterministic remainder and caps at targetAmount', () {
    final p1 = basePocket.copyWith(id: 'p1', name: 'MacBook', currentAmount: 990000); // needs 10.000
    final p2 = basePocket.copyWith(id: 'p2', name: 'Liburan', currentAmount: 100000); // needs 900.000
    final p3 = basePocket.copyWith(id: 'p3', name: 'Motor', currentAmount: 0, targetAmount: const Value(null));

    final result = PocketSurplusSweepService.calculateSweep(
      leftoverSurplus: 100000,
      pockets: [p1, p2, p3],
    );

    expect(result.length, 3);
    // Water-fill: p1 capped at 10.000 (reachesTarget), remaining 90.000 split evenly to p2 (45.000) & p3 (45.000)
    expect(result[0].pocket.id, 'p1');
    expect(result[0].amount, 10000);
    expect(result[0].reachesTarget, isTrue);

    expect(result[1].pocket.id, 'p2');
    expect(result[1].amount, 45000);
    expect(result[1].reachesTarget, isFalse);

    expect(result[2].pocket.id, 'p3');
    expect(result[2].amount, 45000);
    expect(result[2].reachesTarget, isFalse);
  });

  test('TriggerDailySurplusSweepEvent sweeps leftover daily quota atomically and deduplicates same day', () async {
    ProfilePreferencesStorage.resetForTest();
    final repo = DriftFinanceRepository(db);
    final bloc = FinanceBloc(repository: repo);
    addTearDown(bloc.close);

    bloc.add(const LoadFinanceData());
    await bloc.stream.firstWhere((s) => s.status == FinanceStatus.success && s.wallets.isNotEmpty);

    final wallet = bloc.state.wallets.first;
    await repo.updateWalletBalance(wallet.id, 3000000);
    await bloc.stream.firstWhere((s) => s.wallets.any((w) => w.id == wallet.id && w.balance == 3000000) && s.metrics.safeToSpendDaily > 0);

    final beforeTotalBal = bloc.state.wallets.fold<double>(0.0, (s, w) => s + w.balance);
    final refDate = DateTime(2026, 12, 4, 9, 0);

    bloc.add(TriggerDailySurplusSweepEvent(referenceDate: refDate));
    await bloc.stream.firstWhere(
      (s) =>
          s.pockets.any((p) => p.id == 'p_tpl' && p.currentAmount > 0) &&
          s.wallets.fold<double>(0.0, (sum, w) => sum + w.balance) < beforeTotalBal,
    );

    final sweptPocket = bloc.state.pockets.firstWhere((p) => p.id == 'p_tpl');
    final afterTotalBal = bloc.state.wallets.fold<double>(0.0, (s, w) => s + w.balance);
    expect(sweptPocket.currentAmount, greaterThan(0));
    expect(afterTotalBal, closeTo(beforeTotalBal - sweptPocket.currentAmount, 0.01));

    // Second trigger on the same day must be deduplicated (no double sweep)
    final amountAfterFirst = sweptPocket.currentAmount;
    bloc.add(TriggerDailySurplusSweepEvent(referenceDate: refDate));
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(bloc.state.pockets.firstWhere((p) => p.id == 'p_tpl').currentAmount, amountAfterFirst);
  });
}
