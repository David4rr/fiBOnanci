import 'dart:io';

import 'package:fibonanci_app/core/storage/daily_budget_snapshot_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;
  late File storeFile;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fibonanci_snap_test_');
    storeFile = File('${tempDir.path}/daily_budget_snapshots.json');
    DailyBudgetSnapshotStore.setStorageFile(storeFile);
  });

  tearDown(() async {
    DailyBudgetSnapshotStore.resetForTest();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  test('persists daily snapshots, sanitizes extreme values, rejects corrupt keys, and prunes deleted profiles', () async {
    await DailyBudgetSnapshotStore.load();

    // Records valid finite value and clamps NaN / negative to 0.
    await DailyBudgetSnapshotStore.recordTodaySnapshot('p1', DateTime(2026, 12, 26), 150000);
    await DailyBudgetSnapshotStore.recordTodaySnapshot('p1', DateTime(2026, 12, 27), double.nan);
    await DailyBudgetSnapshotStore.recordTodaySnapshot('p2', DateTime(2026, 12, 27), -500);

    // Reload from disk to verify atomic persistence.
    DailyBudgetSnapshotStore.setStorageFile(storeFile);
    await DailyBudgetSnapshotStore.load();

    final p1 = DailyBudgetSnapshotStore.getSnapshots('p1');
    expect(p1[DateTime(2026, 12, 26)], 150000);
    expect(p1[DateTime(2026, 12, 27)], 0);
    expect(DailyBudgetSnapshotStore.getSnapshots('p2')[DateTime(2026, 12, 27)], 0);

    // Invalid date keys & non-numeric values are dropped cleanly on load.
    await storeFile.writeAsString(
      '{"profiles":{"p1":{"2026-02-31":999,"2026-11-10":120000,"bad":"oops","2026-11-11":-1}}}',
    );
    DailyBudgetSnapshotStore.setStorageFile(storeFile);
    await DailyBudgetSnapshotStore.load();
    final sanitized = DailyBudgetSnapshotStore.getSnapshots('p1');
    expect(sanitized.length, 1);
    expect(sanitized[DateTime(2026, 11, 10)], 120000);

    // Removing a profile clears its persisted snapshots.
    await DailyBudgetSnapshotStore.removeProfile('p1');
    DailyBudgetSnapshotStore.setStorageFile(storeFile);
    await DailyBudgetSnapshotStore.load();
    expect(DailyBudgetSnapshotStore.getSnapshots('p1'), isEmpty);
  });
}
