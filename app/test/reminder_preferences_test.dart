import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/core/notifications/subscription_notification_calculator.dart';
import 'package:fibonanci_app/core/storage/reminder_preferences_storage.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/modals/settings/profile_settings_tab.dart';

void main() {
  setUp(() => ReminderPreferencesStorage.resetForTest());

  group('ReminderPreferencesStorage & Calculator', () {
    test('persists enabled reminder days and prevents empty selection', () async {
      final tmpDir = await Directory.systemTemp.createTemp('rem_prefs_');
      addTearDown(() => tmpDir.delete(recursive: true));
      final file = File('${tmpDir.path}/reminder_preferences.json');
      ReminderPreferencesStorage.setStorageFile(file);

      await ReminderPreferencesStorage.toggleDay(7);
      expect(ReminderPreferencesStorage.enabledDays, containsAll([7, 3, 1, 0]));

      await ReminderPreferencesStorage.setEnabledDays({1});
      expect(ReminderPreferencesStorage.enabledDays, {1});

      // Cannot turn off the last remaining option
      await ReminderPreferencesStorage.toggleDay(1);
      expect(ReminderPreferencesStorage.enabledDays, {1});

      // Reload from disk verifies persistence
      ReminderPreferencesStorage.setStorageFile(file);
      await ReminderPreferencesStorage.load();
      expect(ReminderPreferencesStorage.enabledDays, {1});
    });

    test('calculator generates reminders only for selected lead days', () async {
      await ReminderPreferencesStorage.setEnabledDays({7, 1});
      final reminders = SubscriptionNotificationCalculator.calculateReminders(
        subscriptionId: 'sub-1',
        title: 'Cicilan Motor',
        cost: 750000,
        nextDueDate: DateTime(2026, 12, 20),
        referenceDate: DateTime(2026, 12, 10),
      );
      expect(reminders.map((r) => r.daysBefore).toList(), [7, 1]);
    });
  });

  group('SettingsBillReminderSelector Widget', () {
    testWidgets('expands and toggles H-7 chip', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final bloc = FinanceBloc(repository: DriftFinanceRepository(db))..add(const LoadFinanceData());
      addTearDown(bloc.close);
      final loaded = await bloc.stream.firstWhere((s) => s.status == FinanceStatus.success);

      await tester.pumpWidget(
        BlocProvider<FinanceBloc>.value(
          value: bloc,
          child: MaterialApp(
            locale: const Locale('id'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: ProfileSettingsTab(state: loaded)),
          ),
        ),
      );

      final toggle = find.byKey(const Key('settings_bill_reminder_toggle'));
      await tester.ensureVisible(toggle);
      expect(find.text('Pengingat Tagihan'), findsOneWidget);
      expect(find.byKey(const Key('reminder_day_chip_7')), findsNothing);

      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('reminder_day_chip_7')), findsOneWidget);
      expect(find.byKey(const Key('reminder_day_chip_1')), findsOneWidget);

      await tester.tap(find.byKey(const Key('reminder_day_chip_7')));
      await tester.pumpAndSettle();

      expect(ReminderPreferencesStorage.enabledDays, contains(7));
    });
  });
}
