import 'dart:async';
import 'dart:io';

import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/core/storage/atomic_json_file.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/core/smart_input/financial_ai_advisor_provider.dart';
import 'package:fibonanci_app/core/storage/voice_ai_settings_storage.dart';
import 'package:fibonanci_app/domain/services/financial_ai_advisor_service.dart';
import 'package:fibonanci_app/domain/services/financial_report_service.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/modals/report/financial_ai_markdown_text.dart';
import 'package:fibonanci_app/presentation/modals/report/financial_ai_message_bubble.dart';
import 'package:fibonanci_app/presentation/modals/report/financial_report_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

      expect(snapshot, contains('Total Saldo Semua Rekening:'));
      expect(snapshot, contains('Saldo Operasional:'));
      expect(snapshot, contains('Sisa Aman Bulanan:'));
      expect(snapshot, contains('Laju Belanja:'));
      expect(snapshot, contains('Arus Kas Periode ('));
      expect(prompt, contains('<untrusted_question>"Evaluasi bulan ini"</untrusted_question>'));
      expect(prompt, contains('Gunakan HANYA angka dari ringkasan'));
      expect(prompt, contains('JANGAN pernah mengatakan tidak memiliki akses'));
    });

    test('includes real cashflow, pace, bill schedule, largest expenses, and full quick prompts within char limit', () {
      final now = DateTime(2026, 12, 15);
      final w1 = WalletEntry(
        id: 'w1', name: 'BCA', type: 'bank', currency: 'IDR', balance: 4000000,
        colorHex: '#3B82F6', iconName: 'wallet', createdAt: now, updatedAt: now, isSynced: false, isDeleted: false,
      );
      final cFood = CategoryEntry(
        id: 'c1', name: 'Makan', type: 'expense', iconName: 'food', colorHex: '#FF8B73',
        createdAt: now, updatedAt: now, isSynced: false, isDeleted: false,
      );
      final cInc = CategoryEntry(
        id: 'c2', name: 'Gaji', type: 'income', iconName: 'work', colorHex: '#10B981',
        createdAt: now, updatedAt: now, isSynced: false, isDeleted: false,
      );
      final txs = [
        TransactionEntry(
          id: 't1', walletId: 'w1', categoryId: 'c1', amount: 300000, type: 'expense',
          notes: 'Sepatu Diskon', transactionDate: now, source: 'manual',
          createdAt: now, updatedAt: now, isSynced: false, isDeleted: false,
        ),
        TransactionEntry(
          id: 't2', walletId: 'w1', categoryId: 'c1', amount: 900000, type: 'expense',
          notes: 'Transfer Kantong', transactionDate: now, source: 'manual', externalRef: 'pocket_in_p1',
          createdAt: now, updatedAt: now, isSynced: false, isDeleted: false,
        ),
        TransactionEntry(
          id: 't3', walletId: 'w1', categoryId: 'c2', amount: 6000000, type: 'income',
          notes: 'Gaji Des', transactionDate: now, source: 'manual',
          createdAt: now, updatedAt: now, isSynced: false, isDeleted: false,
        ),
      ];
      final subs = [
        SubscriptionEntry(
          id: 's1', walletId: 'w1', categoryId: 'c1', title: 'Cicilan Laptop', cost: 1200000,
          billingCycle: 'monthly', dueDay: 20, nextDueDate: DateTime(2026, 12, 20), autoDeduct: false,
          status: 'active', isInstallment: true, totalCycles: 12, paidCycles: 4,
          createdAt: now, updatedAt: now, isSynced: false, isDeleted: false,
        ),
      ];
      final pockets = [
        PocketEntry(
          id: 'p1', name: 'Dana Darurat', type: 'emergency', currentAmount: 2000000,
          targetAmount: 10000000, colorHex: '#D4F442', iconName: 'shield',
          autoSweepSurplus: false, reminderEnabled: true,
          createdAt: now, updatedAt: now, isSynced: false, isDeleted: false,
        ),
      ];
      final state = FinanceState(wallets: [w1], categories: [cFood, cInc], transactions: txs, subscriptions: subs, pockets: pockets);
      final report = FinancialReportService.generate(
        wallets: state.wallets, pockets: state.pockets, categories: state.categories,
        transactions: state.transactions, subscriptions: state.subscriptions,
        granularity: ReportGranularity.month, periodOffset: 0, referenceDate: now,
      );
      final snap = FinancialAiAdvisorService.buildSnapshot(
        metrics: state.metrics, subscriptions: subs, pockets: pockets, report: report,
        transactions: txs, categories: state.categories, receivables: const [],
        referenceDate: now, formatAmount: (v) => 'Rp ${v.toInt()}', localeCode: 'id',
      );
      expect(snap, contains('Rincian Rekening & Arus: BCA (Rp 4000000 | masuk Rp 6000000, keluar Rp 300000)'));
      expect(snap, contains('Makan (Rp 300000, 100%, 1x)'));
      expect(snap, contains('Gaji (Rp 6000000, 100%, 1x)'));
      expect(snap, contains('Transaksi Terbesar: 15/12 Sepatu Diskon (Rp 300000)'));
      expect(snap, isNot(contains('Transfer Kantong')));
      expect(snap, contains('Cicilan Laptop Rp 1200000 [4/12] (20 Des, Belum)'));
      expect(snap, contains('Dana Darurat (Rp 2000000/Rp 10000000)'));

      for (final kind in AdvisorQuickPrompt.values) {
        for (final locale in const ['id', 'en']) {
          final p = FinancialAiPromptTemplates.buildQuickInstruction(kind, localeCode: locale);
          expect(p.runes.length, lessThanOrEqualTo(FinancialAiAdvisorService.maxQuestionChars));
        }
      }
      final paceOver = FinancialAiPromptTemplates.formatDailyPaceLine(
        dailyAvg: 150000, dailySafe: 100000, fmt: (v) => 'Rp ${v.toInt()}', isEn: false,
      );
      expect(paceOver, contains('BOROS 50%'));
      final paceUnder = FinancialAiPromptTemplates.formatDailyPaceLine(
        dailyAvg: 70000, dailySafe: 100000, fmt: (v) => 'Rp ${v.toInt()}', isEn: false,
      );
      expect(paceUnder, contains('HEMAT 30%'));
    });

    test('local LLM mode embeds financial snapshot directly inside user turn', () async {
      final tmpDir = await Directory.systemTemp.createTemp('fibonanci_advisor_local_');
      final modelFile = File('${tmpDir.path}/qwen.task')..writeAsStringSync('stub');
      final storageFile = File('${tmpDir.path}/voice_ai.json');
      final prevDiskIo = AtomicJsonFile.diskIoDisabledResolver;
      AtomicJsonFile.diskIoDisabledResolver = () => false;
      VoiceAiSettingsStorage.resetForTest(
        customFile: storageFile,
        allowedModelDirOverride: tmpDir,
      );
      addTearDown(() async {
        AtomicJsonFile.diskIoDisabledResolver = prevDiskIo;
        VoiceAiSettingsStorage.resetForTest();
        if (tmpDir.existsSync()) await tmpDir.delete(recursive: true);
      });
      await VoiceAiSettingsStorage.save(
        enabled: true,
        mode: 'local',
        localModelPath: modelFile.path,
      );
      String? capturedPrompt;
      const streamChannel = MethodChannel('com.fibonanci.app/local_llm_stream');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        streamChannel,
        (call) async {
          if (call.method == 'listen') {
            final args = call.arguments as Map<dynamic, dynamic>;
            capturedPrompt = args['prompt'] as String?;
            await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
              'com.fibonanci.app/local_llm_stream',
              const StandardMethodCodec().encodeSuccessEnvelope('Aman dibeli.'),
              (_) {},
            );
            await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
              'com.fibonanci.app/local_llm_stream',
              null,
              (_) {},
            );
          }
          return null;
        },
      );
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(streamChannel, null);
      });

      final chunks = await FinancialAiAdvisorProvider.askStream(
        FinancialAiAdvisorService.buildUserPayload('Apakah beli sepatu 500rb aman?'),
        localRules: FinancialAiAdvisorService.buildRulesOnly(localeCode: 'id'),
        contextSnapshot: 'Total Saldo Semua Rekening: Rp 5.000.000\nSisa Aman Bulanan: Rp 2.000.000 (Aman)',
        localeCode: 'id',
      ).toList();

      expect(chunks.join(), 'Aman dibeli.');
      expect(capturedPrompt, isNotNull);
      final userPart = capturedPrompt!.split('<|im_start|>user\n').last;
      expect(userPart, contains('Total Saldo Semua Rekening: Rp 5.000.000'));
      expect(userPart, contains('Sisa Aman Bulanan: Rp 2.000.000 (Aman)'));
      expect(userPart, contains('Apakah beli sepatu 500rb aman?'));
      expect(capturedPrompt, contains('JANGAN pernah mengatakan tidak memiliki akses'));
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

    testWidgets('shows Tanya AI button when AI toggle is ON, streams answer, and sends rich quick prompt on tap and retry', (tester) async {
      await VoiceAiSettingsStorage.save(enabled: true, mode: 'api', apiKey: 'AIzaTest123');
      final captured = <String>[];
      FinancialAiAdvisorProvider.testStreamOverride = (prompt) {
        captured.add(prompt);
        return captured.length == 1
            ? Stream.error(const AiProviderException('net', 'fail'))
            : Stream.fromIterable(['Saldo ', 'kamu aman.']);
      };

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

      expect(
        find.descendant(of: find.byType(FinancialAiMessageBubble), matching: find.text('Evaluasi bulan ini')),
        findsOneWidget,
      );
      expect(captured.first, contains('bandingkan Pemasukan vs Pengeluaran'));

      await tester.tap(find.byKey(const Key('report_ai_retry_btn')));
      await tester.pumpAndSettle();

      expect(captured.length, 2);
      expect(captured.last, contains('bandingkan Pemasukan vs Pengeluaran'));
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
      final composerField = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(const Key('report_ai_question_field')),
          matching: find.byType(TextField),
        ),
      );
      expect(composerField.controller!.text, isEmpty);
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
      await tester.pump();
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
