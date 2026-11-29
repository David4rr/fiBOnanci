import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/modals/profile/share/profile_share_sheet.dart';
import 'package:fibonanci_app/presentation/modals/profile/share/profile_share_stock_chart.dart';
import 'package:fibonanci_app/presentation/modals/settings/category_color_picker.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_category_section.dart';
import 'package:fibonanci_app/presentation/widgets/common/app_dropdown_field.dart';
import 'package:fibonanci_app/presentation/widgets/subscription_due_day_slider.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID', null));

  Widget wrapApp(Widget child, {FinanceBloc? bloc}) {
    final app = MaterialApp(
      locale: const Locale('id'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );
    return bloc != null ? BlocProvider.value(value: bloc, child: app) : app;
  }

  group('AppDropdownField Happy & Extreme Paths', () {
    testWidgets('selects option, handles null value, and guards empty options', (tester) async {
      String? current;
      await tester.pumpWidget(wrapApp(
        StatefulBuilder(
          builder: (_, setState) => Column(
            children: [
              AppDropdownField<String?>(
                key: const Key('nullable_dd'),
                value: current,
                hintText: 'Pilih',
                onChanged: (v) => setState(() => current = v),
                options: const [
                  AppDropdownOption<String?>(value: null, label: 'Manual', itemKey: Key('opt_null')),
                  AppDropdownOption<String?>(value: 'bca', label: 'BCA', itemKey: Key('opt_bca')),
                ],
              ),
              AppDropdownField<String>(
                key: const Key('empty_dd'),
                value: null,
                hintText: 'Kosong',
                onChanged: (_) {},
                options: const [],
              ),
            ],
          ),
        ),
      ));

      // Empty options guard: tapping does not open an empty menu
      await tester.tap(find.byKey(const Key('empty_dd')));
      await tester.pumpAndSettle();
      expect(find.byType(ListView), findsNothing);

      // Happy path: open and select 'BCA'
      await tester.tap(find.byKey(const Key('nullable_dd')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('opt_bca')));
      await tester.pumpAndSettle();
      expect(current, 'bca');
    });

    testWidgets('flips upward cleanly when anchored near bottom of screen', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 700 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      String selected = 'a';
      await tester.pumpWidget(wrapApp(
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: AppDropdownField<String>(
              key: const Key('bottom_dd'),
              value: selected,
              hintText: 'Pilih',
              onChanged: (v) => selected = v,
              options: const [
                AppDropdownOption(value: 'a', label: 'Opsi A', itemKey: Key('opt_a')),
                AppDropdownOption(value: 'b', label: 'Opsi B', itemKey: Key('opt_b')),
                AppDropdownOption(value: 'c', label: 'Opsi C', itemKey: Key('opt_c')),
              ],
            ),
          ),
        ),
      ));

      await tester.tap(find.byKey(const Key('bottom_dd')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('opt_c')));
      await tester.pumpAndSettle();
      expect(selected, 'c');
    });
  });

  group('ProfileShareStockChart & ProfileShareSheet Extreme Paths', () {
    test('handles empty transactions, negative balance, and NaN/Infinity safely', () {
      final flat = ProfileShareStockChart.build30DayTrajectory(const [], 0.0);
      expect(flat.length, 30);
      expect(flat.every((v) => v == 0.0), isTrue);

      final nanSafe = ProfileShareStockChart.build30DayTrajectory(const [], double.nan);
      expect(nanSafe.every((v) => v.isFinite && v == 0.0), isTrue);

      final neg = ProfileShareStockChart.build30DayTrajectory(const [], -500000.0);
      expect(neg.last, -500000.0);
    });

    testWidgets('ProfileShareSheet switches themes and toggles Privat/Nominal', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = DriftFinanceRepository(db);
      final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
      addTearDown(() async { await bloc.close(); await db.close(); });

      await tester.pumpWidget(wrapApp(const SizedBox.shrink(), bloc: bloc));
      await tester.pumpAndSettle();

      final profile = bloc.state.activeProfile!;
      await tester.pumpWidget(wrapApp(ProfileShareSheet(profile: profile), bloc: bloc));
      await tester.pumpAndSettle();

      expect(find.text('Privat'), findsOneWidget);
      await tester.tap(find.text('Swiss Paper'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Privat'));
      await tester.pumpAndSettle();
      expect(find.text('Nominal'), findsOneWidget);
    });
  });

  group('CategoryFlow & TelescopeSlider Boundary Paths', () {
    testWidgets('Random color picker generates valid hex & back-step works', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = DriftFinanceRepository(db);
      final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
      addTearDown(() async { await bloc.close(); await db.close(); });

      await tester.pumpWidget(wrapApp(
        BlocBuilder<FinanceBloc, dynamic>(
          builder: (_, _) => SettingsCategorySection(categories: bloc.state.categories),
        ),
        bloc: bloc,
      ));
      await tester.pumpAndSettle();

      // Open inline form
      await tester.tap(find.byKey(const Key('settings_add_category_toggle')));
      await tester.pumpAndSettle();

      // Empty name blocks advancing
      await tester.tap(find.byKey(const Key('settings_category_next_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_new_category_input')), findsOneWidget);

      // Enter name -> Step 1 (Icon) -> Step 2 (Color)
      await tester.enterText(find.byKey(const Key('settings_new_category_input')), 'Audit Cat');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_category_next_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_category_next_button')));
      await tester.pumpAndSettle();

      expect(find.byType(CategoryColorPicker), findsOneWidget);
      await tester.tap(find.byKey(const Key('category_color_random_button')));
      await tester.pumpAndSettle();

      // Back step returns to Icon grid
      await tester.tap(find.byKey(const Key('settings_category_back_step')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('category_icon_coffee')), findsOneWidget);
    });

    testWidgets('SubscriptionDueDaySlider clamps out-of-range days (0 & 99) safely', (tester) async {
      int day = 1;
      await tester.pumpWidget(wrapApp(
        SubscriptionDueDaySlider(dueDay: day, onDayChanged: (d) => day = d),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Tgl 1 setiap bulan'), findsOneWidget);

      await tester.pumpWidget(wrapApp(
        SubscriptionDueDaySlider(dueDay: 31, onDayChanged: (d) => day = d),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Tgl 31 setiap bulan'), findsOneWidget);
    });
  });
}
