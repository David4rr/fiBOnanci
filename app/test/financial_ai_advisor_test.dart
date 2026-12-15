import 'dart:async';

import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/core/smart_input/financial_ai_advisor_provider.dart';
import 'package:fibonanci_app/core/storage/voice_ai_settings_storage.dart';
import 'package:fibonanci_app/domain/services/financial_ai_advisor_service.dart';
import 'package:fibonanci_app/domain/services/financial_report_service.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/modals/report/financial_ai_markdown_text.dart';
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

    testWidgets('supports multi-turn chat, keyboard send, markdown formatting, stop, retry, and reset', (tester) async {
      await VoiceAiSettingsStorage.save(enabled: true, mode: 'api', apiKey: 'AIzaTest123');
      final firstCtrl = StreamController<String>();
      FinancialAiAdvisorProvider.testStreamOverride = (_) => firstCtrl.stream;

      await tester.pumpWidget(wrapTab(FinanceState()));
      await tester.pumpAndSettle();

      final btn = find.byKey(const Key('report_ask_ai_button'));
      await tester.ensureVisible(btn);
      await tester.tap(btn);
      await tester.pumpAndSettle();

      // Turn 1: keyboard send triggers streaming, Stop preserves partial output.
      await tester.enterText(find.byKey(const Key('report_ai_question_field')), 'Ringkas **saldo**');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      expect(find.byIcon(Icons.stop_rounded), findsOneWidget);
      firstCtrl.add('- **Saldo** aman');
      await tester.pump();
      await tester.pump();

      await tester.tap(find.byKey(const Key('report_ai_send_btn'))); // Stop button while generating
      await tester.pump();
      expect(find.byIcon(Icons.stop_rounded), findsNothing);
      await tester.pumpAndSettle();
      unawaited(firstCtrl.close());

      expect(
        find.descendant(of: find.byType(ListView), matching: find.text('Ringkas **saldo**')),
        findsOneWidget,
      );
      expect(find.textContaining('•  Saldo aman'), findsOneWidget);
      expect(find.text('Dihentikan'), findsOneWidget);

      // Turn 2: error shows Retry button, Retry succeeds while keeping Turn 1 visible.
      FinancialAiAdvisorProvider.testStreamOverride = (_) => Stream.error(const AiProviderException('net_err', 'fail'));
      await tester.enterText(find.byKey(const Key('report_ai_question_field')), 'Cek tagihan');
      await tester.tap(find.byKey(const Key('report_ai_send_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('report_ai_retry_btn')), findsOneWidget);
      FinancialAiAdvisorProvider.testStreamOverride = (_) => Stream.value('Tagihan terkendali.');
      await tester.tap(find.byKey(const Key('report_ai_retry_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Ringkas **saldo**'), findsOneWidget);
      expect(find.text('Tagihan terkendali.'), findsOneWidget);

      // Reset clears conversation back to empty state.
      await tester.tap(find.byKey(const Key('report_ai_reset_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Tagihan terkendali.'), findsNothing);
      expect(find.text('Pilih pertanyaan cepat di atas atau ketik pertanyaanmu.'), findsOneWidget);
    });

    testWidgets('buildAiFormattedText strips raw markdown markers', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: buildAiFormattedText(
            '### Ringkasan\n- **Makan**: 50%\nSaldo oke.',
            baseStyle: const TextStyle(fontSize: 14, color: Colors.white),
            boldColor: Colors.white,
            bulletColor: Colors.yellow,
          ),
        ),
      ));
      expect(find.text('Ringkasan\n•  Makan: 50%\nSaldo oke.'), findsOneWidget);
    });

    testWidgets('opens Tanya AI and Riwayat inline via onNavigate without pushing modal sheets', (tester) async {
      await VoiceAiSettingsStorage.save(enabled: true, mode: 'api', apiKey: 'AIzaTest123');
      ReportSubRoute? route;
      await tester.pumpWidget(StatefulBuilder(
        builder: (_, setState) => MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FinancialReportTab(
              state: FinanceState(),
              activeRoute: route,
              onNavigate: (r) => setState(() => route = r),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('report_ask_ai_button')));
      await tester.tap(find.byKey(const Key('report_ask_ai_button')));
      await tester.pumpAndSettle();
      expect(route, ReportSubRoute.aiAdvisor);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byKey(const Key('report_ai_question_field')), findsOneWidget);

      // Navigate back inline and open Riwayat inline too.
      route = null;
      await tester.pumpWidget(StatefulBuilder(
        builder: (_, setState) => MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FinancialReportTab(
              state: FinanceState(),
              activeRoute: route,
              onNavigate: (r) => setState(() => route = r),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('report_history_button')));
      await tester.tap(find.byKey(const Key('report_history_button')));
      await tester.pumpAndSettle();
      expect(route, ReportSubRoute.history);
      expect(find.byType(BottomSheet), findsNothing);
    });
  });
}
