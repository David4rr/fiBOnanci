import 'dart:async';
import 'dart:developer' as dev;
import 'package:drift/drift.dart' as drift;

import '../../data/database/app_database.dart';
import '../notification_parser/notification_blacklist.dart';
import '../notification_parser/notification_parser.dart';
import '../notification_parser/notification_text_sanitizer.dart';
import '../smart_input/hybrid_smart_transaction_parser.dart';
import '../smart_input/smart_transaction_draft.dart';
import '../storage/notification_preferences_storage.dart';
import '../storage/voice_ai_settings_storage.dart';

/// Guarded optional Tier-2 AI parser invocation and timestamp-ordered balance snapshot sync.
class NotificationAiAssist {
  NotificationAiAssist._();

  static const _logName = 'fibonanci.notification.assist';
  static final _financialCueRx = RegExp(
    r'\b(?:rp\.?|idr|transfer|trf|pembayaran|bayar|qris|debit|kredit|masuk|keluar|top\s*-?\s*up|mutasi)\b',
    caseSensitive: false,
  );
  static final _digitRx = RegExp(r'\d');

  static bool looksLikeFinancialText(String combined) {
    final trimmed = NotificationTextSanitizer.stripControlChars(combined).trim();
    if (trimmed.isEmpty) return false;
    if (NotificationBlacklist.isStrictSecurity(trimmed) ||
        NotificationBlacklist.isNonFinalStatus(trimmed) ||
        NotificationBlacklist.isBlacklisted(trimmed)) {
      return false;
    }
    return _digitRx.hasMatch(trimmed) && _financialCueRx.hasMatch(trimmed);
  }

  /// Runs configured Tier-2 AI parser strictly after security/non-final guards.
  /// Rejects unverified types, blank counterparties, or out-of-range nominals (zero guessed defaults).
  static Future<ParsedNotificationResult?> tryParse({
    required AppDatabase db,
    required String effectivePkg,
    required String title,
    required String text,
    required List<CategoryEntry> categories,
    DateTime? ts,
  }) async {
    if (!NotificationPreferencesStorage.aiFallbackEnabled || !VoiceAiSettingsStorage.isActive) {
      return null;
    }
    final provider = HybridSmartTransactionParser.configuredAiProvider;
    if (provider == null) return null;

    final combined = NotificationTextSanitizer.stripControlChars('$title $text').trim();
    if (!looksLikeFinancialText(combined)) return null;

    try {
      final wallets = await (db.select(db.wallets)..where((w) => w.isDeleted.equals(false))).get();
      final sanitized = NotificationTextSanitizer.stripSecurityFooters(combined);
      final draft = await provider
          .parseTransaction(
            rawText: sanitized,
            source: SmartInputSource.gallery,
            wallets: wallets,
            categories: categories,
          )
          .timeout(const Duration(seconds: 8));
      if (draft == null) return null;
      final amount = draft.amount;
      if (amount == null || !amount.isFinite || amount <= 0 || amount > NotificationTextSanitizer.maxValidAmount) {
        return null;
      }
      if (draft.type != 'income' && draft.type != 'expense') return null;
      final cp = NotificationTextSanitizer.stripControlChars(draft.notes ?? '').trim();
      if (cp.isEmpty) return null;
      return ParsedNotificationResult(
        amount: amount,
        type: draft.type,
        counterparty: cp,
        confidence: draft.confidence.isFinite ? draft.confidence.clamp(0.1, 0.9) : 0.5,
        externalRef: NotificationParser.computeFingerprint(
          effectivePkg: effectivePkg,
          amount: amount,
          type: draft.type,
          counterparty: cp,
          timestamp: ts,
        ),
      );
    } on TimeoutException catch (e, st) {
      dev.log('AI assist timed out', name: _logName, error: e, stackTrace: st);
      return null;
    } on Object catch (e, st) {
      dev.log('AI assist failed (${e.runtimeType})', name: _logName, error: e, stackTrace: st);
      return null;
    }
  }

  /// Syncs exact balance from notification text only when this transaction is the latest on the wallet.
  static Future<double?> syncBalanceSnapshotIfLatest({
    required String text,
    required AppDatabase db,
    required String walletId,
    required String txId,
    required DateTime effectiveTs,
    required double balanceBeforeTx,
  }) async {
    final exactBal = NotificationTextSanitizer.extractBalance(text);
    if (exactBal == null || !exactBal.isFinite || exactBal < 0 || exactBal > NotificationTextSanitizer.maxValidAmount) {
      return null;
    }
    final latest = await (db.select(db.transactions)
          ..where((t) => t.walletId.equals(walletId) & t.isDeleted.equals(false))
          ..orderBy([(t) => drift.OrderingTerm.desc(t.transactionDate)])
          ..limit(1))
        .getSingleOrNull();
    if (latest != null && latest.id != txId && latest.transactionDate.isAfter(effectiveTs)) {
      return null;
    }
    await db.updateWalletBalance(walletId, exactBal);
    return balanceBeforeTx;
  }
}
