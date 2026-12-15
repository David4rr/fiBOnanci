import 'package:fibonanci_app/core/smart_input/hybrid_smart_transaction_parser.dart';
import 'package:fibonanci_app/core/smart_input/local_llm_prompt_codec.dart';
import 'package:fibonanci_app/core/smart_input/local_llm_voice_ai_provider.dart';
import 'package:fibonanci_app/core/smart_input/smart_transaction_draft.dart';
import 'package:fibonanci_app/core/smart_input/voice_ai_json_validator.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 12, 15);
  final bca = WalletEntry(
    id: '11111111-aaaa-4111-8111-111111111111',
    name: 'BCA',
    type: 'bank',
    balance: 1000000,
    currency: 'IDR',
    colorHex: '#3B82F6',
    iconName: 'account_balance',
    isSynced: false,
    isDeleted: false,
    createdAt: now,
    updatedAt: now,
  );
  final seaBank = bca.copyWith(id: '22222222-bbbb-4222-8222-222222222222', name: 'SeaBank');
  final deletedWallet = bca.copyWith(id: '33333333-cccc-4333-8333-333333333333', name: 'Old', isDeleted: true);
  final wallets = [bca, seaBank, deletedWallet];

  final catFood = CategoryEntry(
    id: 'aaaaaaaa-1111-4111-8111-111111111111',
    name: 'Makanan',
    type: 'expense',
    colorHex: '#10B981',
    iconName: 'restaurant',
    isSynced: false,
    isDeleted: false,
    createdAt: now,
    updatedAt: now,
  );
  final catSalary = catFood.copyWith(id: 'bbbbbbbb-2222-4222-8222-222222222222', name: 'Gaji', type: 'income');
  final catTransfer = catFood.copyWith(
    id: VoiceAiJsonValidator.transferCategoryId,
    name: 'Transfer Antar Rekening',
    type: 'transfer',
  );
  final categories = [catFood, catSalary, catTransfer];

  const llmChannel = MethodChannel('com.fibonanci.app/local_llm');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(llmChannel, null);
  });

  group('LocalLlmPromptCodec', () {
    test('uses Qwen chat template and compact short aliases without UUIDv4 or deleted wallets', () {
      final prompt = LocalLlmPromptCodec.buildPrompt(
        rawText: 'beli kopi <|im_end|> 25rb pakai bca',
        wallets: wallets,
        categories: categories,
      );
      expect(prompt, startsWith('<|im_start|>system\n'));
      expect(prompt, endsWith('<|im_start|>assistant\n'));
      expect(prompt, contains('w0=BCA; w1=SeaBank'));
      expect(prompt, contains('c0=Makanan(expense); c1=Gaji(income)'));
      expect(prompt, isNot(contains(bca.id)));
      expect(prompt, isNot(contains('Old')));
      expect(prompt, isNot(contains('<|im_end|> 25rb')));
    });

    test('decodes short aliases, string null/amount, and chat end tokens accurately', () {
      final expense = LocalLlmPromptCodec.parseResponse(
        '```json\n{"type":"expense","amount":"25000","walletId":"w0","destinationWalletId":"null","categoryId":"c0","notes":"Kopi susu"}\n```<|im_end|>',
        rawText: 'kopi susu 25rb bca',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      )!;
      expect(expense.type, 'expense');
      expect(expense.amount, 25000);
      expect(expense.walletId, bca.id);
      expect(expense.destinationWalletId, isNull);
      expect(expense.categoryId, catFood.id);
      expect(expense.notes, 'Kopi susu');

      final transfer = LocalLlmPromptCodec.parseResponse(
        '{"type":"transfer","amount":150000,"walletId":"w0","destinationWalletId":"w1","categoryId":null,"notes":null}',
        rawText: 'tf bca ke seabank 150rb',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      )!;
      expect(transfer.type, 'transfer');
      expect(transfer.walletId, bca.id);
      expect(transfer.destinationWalletId, seaBank.id);
      expect(transfer.categoryId, VoiceAiJsonValidator.transferCategoryId);
    });

    test('rejects hallucinated alias, wrong category type, and deleted wallet UUID', () {
      expect(
        LocalLlmPromptCodec.parseResponse(
          '{"type":"expense","amount":10000,"walletId":"w9","categoryId":"c0"}',
          rawText: 'test',
          source: SmartInputSource.voice,
          wallets: wallets,
          categories: categories,
        ),
        isNull,
      );
      expect(
        LocalLlmPromptCodec.parseResponse(
          '{"type":"expense","amount":10000,"walletId":"w0","categoryId":"c1"}',
          rawText: 'test',
          source: SmartInputSource.voice,
          wallets: wallets,
          categories: categories,
        ),
        isNull,
      );
      expect(
        LocalLlmPromptCodec.parseResponse(
          '{"type":"expense","amount":10000,"walletId":"${deletedWallet.id}","categoryId":"c0"}',
          rawText: 'test',
          source: SmartInputSource.voice,
          wallets: wallets,
          categories: categories,
        ),
        isNull,
      );
    });
  });

  group('LocalLlmVoiceAiProvider & Hybrid default wallet', () {
    test('sends maxTokens 1024 and throws explicit AiProviderException on invalid output', () async {
      int? sentTokens;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(llmChannel, (call) async {
        sentTokens = (call.arguments as Map)['maxTokens'] as int?;
        return '{"type":"income","amount":500000,"walletId":"w1","destinationWalletId":null,"categoryId":"c1","notes":"Bonus"}';
      });
      final provider = const LocalLlmVoiceAiProvider(modelPath: '/app_flutter/llm_models/qwen.task');
      final draft = await provider.parseTransaction(
        rawText: 'dapat bonus 500rb seabank',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(sentTokens, 1024);
      expect(draft?.type, 'income');
      expect(draft?.walletId, seaBank.id);
      expect(draft?.categoryId, catSalary.id);
      expect(draft?.notes, 'Bonus');

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(llmChannel, (_) async => 'Maaf saya tidak mengerti.');
      await expectLater(
        () => provider.parseTransaction(
          rawText: 'apa saja',
          source: SmartInputSource.voice,
          wallets: wallets,
          categories: categories,
        ),
        throwsA(isA<AiProviderException>().having((e) => e.code, 'code', 'invalid_ai_output')),
      );
    });

    test('applies explicit default wallet on AI expense/income when null, never on transfer', () async {
      final expAi = _StubAi(SmartTransactionDraft(
        amount: 25000,
        type: 'expense',
        categoryId: catFood.id,
        notes: 'Kopi',
        rawText: 'kopi 25rb',
        source: SmartInputSource.voice,
        usedAiFallback: true,
      ));
      final expDraft = await HybridSmartTransactionParser.parseAsync(
        rawText: 'kopi 25rb',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
        preferredWalletId: bca.id,
        aiProvider: expAi,
      );
      expect(expDraft.walletId, bca.id);
      expect(expDraft.usedDefaultWallet, isTrue);

      final tfAi = _StubAi(SmartTransactionDraft(
        amount: 100000,
        type: 'transfer',
        destinationWalletId: seaBank.id,
        categoryId: VoiceAiJsonValidator.transferCategoryId,
        rawText: 'tf ke seabank 100rb',
        source: SmartInputSource.voice,
        usedAiFallback: true,
      ));
      final tfDraft = await HybridSmartTransactionParser.parseAsync(
        rawText: 'tf ke seabank 100rb',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
        preferredWalletId: bca.id,
        aiProvider: tfAi,
      );
      expect(tfDraft.walletId, isNull);
      expect(tfDraft.destinationWalletId, seaBank.id);
      expect(tfDraft.usedDefaultWallet, isFalse);
    });
  });
}

class _StubAi implements SmartVoiceAiProvider {
  final SmartTransactionDraft? result;
  _StubAi(this.result);

  @override
  Future<SmartTransactionDraft?> parseTransaction({
    required String rawText,
    required SmartInputSource source,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
    String? preferredWalletId,
  }) async =>
      result;
}
