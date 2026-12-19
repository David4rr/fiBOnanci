import 'package:drift/drift.dart' as drift;
import 'package:uuid/uuid.dart';

import '../../data/database/app_database.dart';
import '../notification_parser/gmail_bank_detector.dart';
import '../notification_parser/notification_parser.dart';
import '../notification_parser/notification_text_sanitizer.dart';
import '../smart_input/smart_category_matcher.dart';
import '../storage/notification_preferences_storage.dart';
import 'notification_ai_assist.dart';
import 'notification_deduplicator.dart';
import 'notification_inbox.dart';
import 'notification_transfer_matcher.dart';
import 'notification_wallet_resolver.dart';

/// Processes a single incoming notification inside the per-database serialization lock.
class NotificationIngestionProcessor {
  NotificationIngestionProcessor._();

  static Future<void> process(
    Map<String, dynamic> raw,
    AppDatabase db, {
    Function(String message)? onAutoLogged,
  }) async {
    final pkg = NotificationTextSanitizer.stripControlChars(raw['package'] is String ? raw['package'] as String : '').trim();
    final title = NotificationTextSanitizer.stripControlChars(raw['title'] is String ? raw['title'] as String : '').trim();
    final text = NotificationTextSanitizer.stripControlChars(raw['text'] is String ? raw['text'] as String : '').trim();
    if (pkg.isEmpty || (title.isEmpty && text.isEmpty)) return;

    final rawTs = raw['timestamp'];
    final ts = (rawTs is num && rawTs.isFinite && rawTs > 0) ? DateTime.fromMillisecondsSinceEpoch(rawTs.toInt()) : null;
    final effectiveTs = ts?.toUtc() ?? DateTime.now().toUtc();
    final isGmail = GmailBankDetector.isGmailPackage(pkg);
    final gmailKey = isGmail ? GmailBankDetector.detectProviderKey(title, text) : null;
    if (isGmail && gmailKey == null) return;
    final effectivePkg = gmailKey ?? pkg;

    final categories = await (db.select(db.categories)..where((c) => c.isDeleted.equals(false))).get();
    if (categories.isEmpty) return;

    final parsed = NotificationParser.parse(packageName: pkg, title: title, body: text, timestamp: ts) ??
        await NotificationAiAssist.tryParse(
          db: db, effectivePkg: effectivePkg, title: title, text: text, categories: categories, ts: ts,
        );
    if (parsed == null) {
      if (NotificationAiAssist.looksLikeFinancialText('$title $text')) {
        await NotificationPreferencesStorage.addUnmatched(
          packageName: pkg, title: title, text: text, timestampMs: effectiveTs.millisecondsSinceEpoch, reason: 'unparsed',
        );
      }
      return;
    }

    if (!categories.any((c) => c.type == parsed.type)) return;

    final targetWallet = await NotificationWalletResolver.resolve(
      db: db, pkg: pkg, title: title, text: text, txType: parsed.type,
    );
    if (targetWallet == null) {
      await NotificationPreferencesStorage.addUnmatched(
        packageName: pkg, title: title, text: text, timestampMs: effectiveTs.millisecondsSinceEpoch, reason: 'unmatched_wallet',
      );
      return;
    }

    final recentTxs = await db.getTransactionsPage(profileId: targetWallet.profileId, limit: 200);
    final resolvedCat = SmartCategoryMatcher.matchCategory(
          categories: categories,
          type: parsed.type,
          text: text,
          title: title,
          counterparty: parsed.counterparty,
          recentTransactions: recentTxs,
        ) ??
        categories.where((c) => c.type == parsed.type).firstOrNull;
    if (resolvedCat == null) return;

    final isDup = await NotificationDeduplicator.isDuplicate(
      db: db, walletId: targetWallet.id, type: parsed.type, amount: parsed.amount,
      effectiveTs: effectiveTs, externalRef: parsed.externalRef, counterparty: parsed.counterparty, rawText: '$title $text',
    );
    if (isDup) return;

    final profileName = targetWallet.profileId == null
        ? null
        : await (db.select(db.profiles)..where((t) => t.id.equals(targetWallet.profileId!)))
            .getSingleOrNull()
            .then((p) => p?.fullName ?? p?.username);
    final inboxItem = Map<String, dynamic>.from(raw)
      ..addAll({
        'package': pkg, 'title': title, 'text': text,
        'amount': parsed.amount, 'type': parsed.type, 'counterparty': parsed.counterparty,
        'externalRef': parsed.externalRef, 'walletName': targetWallet.name, 'walletId': targetWallet.id,
        'profileId': targetWallet.profileId, 'profileName': profileName,
        'categoryId': resolvedCat.id, 'categoryName': resolvedCat.name,
      });

    if (NotificationPreferencesStorage.reviewFirstMode) {
      inboxItem['isDraft'] = true;
      NotificationInbox.addPending(inboxItem);
      onAutoLogged?.call('Draft ${targetWallet.name}: Rp ${parsed.amount.toStringAsFixed(0)} (${parsed.counterparty})');
      return;
    }

    final merged = await NotificationTransferMatcher.tryMerge(
      db: db, targetWallet: targetWallet, parsed: parsed, effectiveTs: effectiveTs,
    );
    if (merged != null) {
      inboxItem
        ..['transactionId'] = merged.transactionId
        ..['type'] = 'transfer'
        ..['walletId'] = merged.sourceWallet.id
        ..['walletName'] = merged.sourceWallet.name
        ..['destinationWalletId'] = merged.destinationWallet.id
        ..['destinationWalletName'] = merged.destinationWallet.name
        ..['counterparty'] = merged.note
        ..['categoryId'] = merged.categoryId;
      NotificationInbox.upsertByTransactionId(inboxItem);
      onAutoLogged?.call('${merged.note}: Rp ${parsed.amount.toStringAsFixed(0)}');
      return;
    }

    final txId = const Uuid().v4();
    final now = DateTime.now().toUtc();
    await db.logTransactionWithBalanceMutation(
      tx: TransactionsCompanion(
        id: drift.Value(txId), walletId: drift.Value(targetWallet.id), categoryId: drift.Value(resolvedCat.id),
        amount: drift.Value(parsed.amount), type: drift.Value(parsed.type), notes: drift.Value(parsed.counterparty),
        source: const drift.Value('notification_auto'), externalRef: drift.Value(parsed.externalRef),
        transactionDate: drift.Value(effectiveTs), createdAt: drift.Value(now), updatedAt: drift.Value(now),
      ),
    );
    final priorBal = await NotificationAiAssist.syncBalanceSnapshotIfLatest(
      text: text, db: db, walletId: targetWallet.id, txId: txId, effectiveTs: effectiveTs, balanceBeforeTx: targetWallet.balance,
    );
    inboxItem['transactionId'] = txId;
    if (priorBal != null) inboxItem['balanceBeforeSnapshot'] = priorBal;
    NotificationInbox.addPending(inboxItem);
    final prefix = profileName != null ? '[$profileName] ${targetWallet.name}' : targetWallet.name;
    onAutoLogged?.call('$prefix: ${parsed.type == 'income' ? '+' : '-'}Rp ${parsed.amount.toStringAsFixed(0)} (${parsed.counterparty})');
  }
}
