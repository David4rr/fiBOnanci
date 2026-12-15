import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/core/l10n/locale_notifier.dart';
import 'package:fibonanci_app/core/storage/profile_preferences_storage.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/modals/profile/profile_general_data_card.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_language_selector.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_misc_sub_pages.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_style.dart';

void main() {
  tearDown(() {
    ProfilePreferencesStorage.resetForTest();
    localeNotifier.value = const Locale('id');
  });

  testWidgets('SettingsStyle.menuRow hides chevron when onTap is null and omits empty valueText', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              SettingsStyle.menuRow(
                key: const Key('static_row'),
                title: 'Static Row',
                valueText: 'Active',
              ),
              SettingsStyle.menuRow(
                key: const Key('clean_tappable_row'),
                title: 'Clean Row',
                onTap: () {},
              ),
              SettingsStyle.menuRow(
                key: const Key('empty_value_row'),
                title: 'Empty Value Row',
                valueText: '',
                trailingAction: const Icon(Icons.lock_rounded, size: 16),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const Key('clean_tappable_row')), matching: find.byType(Text)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(const Key('empty_value_row')), matching: find.byType(Text)),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
  });

  test('isBalanceHidden persists across ProfilePreferencesStorage reload and new FinanceBloc', () async {
    final tempDir = await Directory.systemTemp.createTemp('fibonanci_prefs_');
    addTearDown(() => tempDir.deleteSync(recursive: true));
    final prefsFile = File('${tempDir.path}/prefs.json');

    ProfilePreferencesStorage.setStorageFile(prefsFile);
    final db = AppDatabase(NativeDatabase.memory());
    final repo = DriftFinanceRepository(db);

    final bloc1 = FinanceBloc(repository: repo);
    bloc1.add(const LoadFinanceData());
    await bloc1.stream.firstWhere((s) => s.status == FinanceStatus.success);
    bloc1.add(const ToggleBalanceVisibilityEvent(true));
    await bloc1.stream.firstWhere((s) => s.isBalanceHidden);
    await bloc1.close();

    // Simulate fresh app launch
    ProfilePreferencesStorage.setStorageFile(prefsFile);
    await ProfilePreferencesStorage.load();
    final bloc2 = FinanceBloc(repository: repo);
    bloc2.add(const LoadFinanceData());
    final loaded = await bloc2.stream.firstWhere((s) => s.status == FinanceStatus.success);

    expect(loaded.isBalanceHidden, isTrue);
    await bloc2.close();
    await db.close();
  });

  testWidgets('SettingsLanguageSubPage switches app locale between ID and EN', (tester) async {
    localeNotifier.value = const Locale('id');
    var menuTapped = false;

    await tester.pumpWidget(
      ValueListenableBuilder<Locale>(
        valueListenable: localeNotifier,
        builder: (context, locale, _) => MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Column(
                children: [
                  SettingsLanguageSelector(onTap: () => menuTapped = true),
                  Text(AppL10n.of(ctx).financialReportTitle),
                  const Expanded(child: SettingsLanguageSubPage()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Laporan Keuangan'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('settings_language_menu_row')), matching: find.byType(Text)), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings_language_menu_row')));
    expect(menuTapped, isTrue);

    await tester.tap(find.byKey(const Key('settings_language_en')));
    await tester.pumpAndSettle();

    expect(find.text('Financial Report'), findsOneWidget);
    expect(localeNotifier.value.languageCode, 'en');

    await tester.tap(find.byKey(const Key('settings_language_id')));
    await tester.pumpAndSettle();
    expect(find.text('Laporan Keuangan'), findsOneWidget);
    expect(localeNotifier.value.languageCode, 'id');
  });

  testWidgets('SettingsBankAppsSubPage groups Bank/E-Wallet without raw package IDs or overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SettingsBankAppsSubPage())),
    );
    await tester.pumpAndSettle();

    expect(find.text('BANK'), findsOneWidget);
    expect(find.text('BRImo (BRI)'), findsOneWidget);
    expect(find.text('id.co.bri.brimo'), findsNothing);
    expect(find.text('com.bankneo.neobank'), findsNothing);

    await tester.scrollUntilVisible(find.text('E-WALLET'), 200);
    expect(find.text('E-WALLET'), findsOneWidget);
    expect(find.text('OVO'), findsOneWidget);
    expect(find.text('ovo.id'), findsNothing);
  });

  testWidgets('ProfileGeneralDataCard hides empty optional fields and avoids USD (USD)', (tester) async {
    final now = DateTime(2026, 12, 8);
    final profile = ProfileEntry(
      id: 'p1',
      username: 'tester',
      fullName: 'Tester',
      currency: 'USD',
      isActive: true,
      createdAt: now,
      updatedAt: now,
      isSynced: false,
      isDeleted: false,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileGeneralDataCard(profile: profile, walletCount: 2, txCount: 5),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('—'), findsNothing);
    expect(find.text('USD'), findsOneWidget);
    expect(find.text('USD (USD)'), findsNothing);
    expect(find.text('2 Akun'), findsNothing);
    expect(find.text('5 Tercatat'), findsNothing);
  });
}
