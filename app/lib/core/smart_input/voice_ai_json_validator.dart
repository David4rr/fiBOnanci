import 'dart:convert';

import '../../data/database/app_database.dart';
import 'smart_transaction_draft.dart';

/// Shared strict JSON validator for Tier-2 AI Voice/OCR responses.
class VoiceAiJsonValidator {
  static SmartTransactionDraft? parseAndValidate(
    String rawJsonText, {
    required String rawText,
    required SmartInputSource source,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
    String? preferredWalletId,
  }) {
    try {
      var cleaned = rawJsonText.trim();
      final fenceMatch = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(cleaned);
      if (fenceMatch != null) cleaned = fenceMatch.group(1)!.trim();
      final braceStart = cleaned.indexOf('{');
      final braceEnd = cleaned.lastIndexOf('}');
      if (braceStart >= 0 && braceEnd > braceStart) {
        cleaned = cleaned.substring(braceStart, braceEnd + 1);
      }

      final json = jsonDecode(cleaned) as Map<String, dynamic>;
      final rawType = json['type']?.toString();
      final type = (rawType == 'expense' || rawType == 'income' || rawType == 'transfer')
          ? rawType!
          : 'expense';

      final rawAmt = json['amount'];
      final double? amount = (rawAmt is num && rawAmt.isFinite && rawAmt > 0)
          ? rawAmt.toDouble()
          : null;

      final rawWalletId = json['walletId']?.toString();
      final walletId = wallets.any((w) => w.id == rawWalletId)
          ? rawWalletId
          : (preferredWalletId != null && wallets.any((w) => w.id == preferredWalletId)
              ? preferredWalletId
              : (wallets.length == 1 ? wallets.first.id : null));

      final rawDestId = json['destinationWalletId']?.toString();
      final destId = type == 'transfer' &&
              rawDestId != null &&
              rawDestId != walletId &&
              wallets.any((w) => w.id == rawDestId)
          ? rawDestId
          : null;

      final rawCatId = json['categoryId']?.toString();
      final categoryId = type == 'transfer'
          ? '11111111-1111-4111-8111-111111111111'
          : (categories.any((c) => c.id == rawCatId && c.type == type && !c.isDeleted)
              ? rawCatId
              : null);

      final rawNotes = json['notes']?.toString().trim();
      final notes = (rawNotes != null && rawNotes.isNotEmpty) ? rawNotes : null;

      return SmartTransactionDraft(
        amount: amount,
        type: type,
        walletId: walletId,
        destinationWalletId: destId,
        categoryId: categoryId,
        notes: notes,
        rawText: rawText,
        source: source,
        confidence: 0.95,
        usedAiFallback: true,
      );
    } catch (_) {
      return null;
    }
  }

  static String buildPrompt({
    required String rawText,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
  }) {
    final walletList = wallets.map((w) => {'id': w.id, 'name': w.name}).toList();
    final catList = categories
        .where((c) => !c.isDeleted)
        .map((c) => {'id': c.id, 'name': c.name, 'type': c.type})
        .toList();
    return '''
Extract Indonesian financial transaction from text into strict JSON:
{"type":"expense|income|transfer","amount":number|null,"walletId":string|null,"destinationWalletId":string|null,"categoryId":string|null,"notes":string|null}
Rules:
- Only use IDs from wallets and categories below.
- Leave notes null if no specific item, counterparty, or purpose was mentioned. Never put wallet names or type words ("pengeluaran"/"pemasukan") in notes.
Wallets: ${jsonEncode(walletList)}
Categories: ${jsonEncode(catList)}
Text: ${jsonEncode(rawText)}
''';
  }
}
