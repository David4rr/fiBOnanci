import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/core/smart_input/financial_ai_advisor_provider.dart';
import 'package:fibonanci_app/core/storage/voice_ai_settings_storage.dart';
import 'package:fibonanci_app/domain/services/financial_ai_advisor_service.dart';
import 'package:fibonanci_app/domain/services/financial_report_service.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/modals/report/financial_report_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID', null));

  tearDown(() {
    VoiceAiSettingsStorage.resetForTest();
    FinancialAiAdvisorProvider.testStreamOverride = null;
  });

  group('FinancialAiAdvisorService', () {
    test('builds hallucination-safe snapshot and Indonesian prompt', () {
      final state = FinanceState();
      final report = FinancialReportService.generate(
        wallets: state.wallets,
        pockets: state.pockets,
        categories: state.categories,
        transactions: state.transactions,
        subscriptions: state.subscriptions,
        granularity: ReportGranularity.month,
        periodOffset: 0,
        referenceDate: DateTime(2026, 12, 6),
      );
      final snapshot = FinancialAiAdvisorService.buildSnapshot(
        metrics: state.metrics,
        subscriptions: state.subscriptions,
        pockets: state.pockets,
        report: report,
        formatAmount: (v) => 'Rp ${v.toInt()}',
      );
      final prompt = FinancialAiAdvisorService.buildPrompt(
        question: 'Evaluasi bulan ini',
        snapshot: snapshot,
        localeCode: 'id',
      );

      expect(snapshot, contains('Saldo Operasional:'));
      expect(snapshot, contains('Sisa Aman Bulanan:'));
      expect(prompt, contains('<untrusted_question>"Evaluasi bulan ini"</untrusted_question>'));
      expect(prompt, contains('Gunakan HANYA angka dari ringkasan'));
    });
  });

  group('FinancialAiAdvisorSheet & Toggle Gate', () {
    Widget wrapTab(FinanceState state) => MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: FinancialReportTab(state: state)),
        );

    testWidgets('hides Tanya AI button when AI toggle is OFF', (tester) async {
      VoiceAiSettingsStorage.resetForTest();
      await tester.pumpWidget(wrapTab(FinanceState()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('report_ask_ai_button')), findsNothing);
    });

    testWidgets('shows Tanya AI button when AI toggle is ON and streams answer', (tester) async {
      await VoiceAiSettingsStorage.save(enabled: true, mode: 'api', apiKey: 'AIzaTest123');
      FinancialAiAdvisorProvider.testStreamOverride = (_) => Stream.fromIterable(['Saldo ', 'kamu aman.']);

      await tester.pumpWidget(wrapTab(FinanceState()));
      await tester.pumpAndSettle();

      final btn = find.byKey(const Key('report_ask_ai_button'));
      expect(btn, findsOneWidget);

      await tester.ensureVisible(btn);
      await tester.tap(btn);
      await tester.pumpAndSettle();

      expect(find.text('Konsultasi AI'), findsOneWidget);
      await tester.tap(find.text('Evaluasi bulan ini'));
      await tester.pumpAndSettle();

      expect(find.text('Saldo kamu aman.'), findsOneWidget);
    });
  });
}
