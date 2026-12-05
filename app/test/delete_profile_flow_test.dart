import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_delete_profile_sub_page.dart';
import 'package:lottie/lottie.dart';

void main() {
  testWidgets('SettingsDeleteProfileSubPage animates progress and circle-reveals success view', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final bloc = FinanceBloc(repository: DriftFinanceRepository(db))..add(const LoadFinanceData());
    addTearDown(bloc.close);

    final loaded = await bloc.stream.firstWhere((s) => s.status == FinanceStatus.success);
    var completed = false;

    await tester.pumpWidget(
      BlocProvider<FinanceBloc>.value(
        value: bloc,
        child: MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SettingsDeleteProfileSubPage(
              state: loaded,
              onDeleted: () => completed = true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(Lottie), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings_confirm_delete_profile_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('settings_delete_profile_done_btn')), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings_delete_profile_done_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings_delete_profile_done_btn')), findsNothing);
    expect(completed, isTrue);
  });
}
