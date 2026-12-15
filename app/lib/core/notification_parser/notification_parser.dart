import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'bank_notification_parsers.dart';
import 'gmail_bank_detector.dart';
import 'notification_blacklist.dart';
import 'notification_provider_catalog.dart';
import 'notification_text_sanitizer.dart';
import 'parsed_notification.dart';
import 'semantic_notification_classifier.dart';

export 'parsed_notification.dart';

/// Deterministic on-device push notification parser enforcing control-char
/// scrubbing, blacklist/non-final guards, explicit bounds, and UTC epoch fingerprints.
class NotificationParser {
  NotificationParser._();

  static const int _bucketMs = 3 * 60 * 1000;
  static final _multiSpaceRx = RegExp(r'\s+');

  static String computeFingerprint({
    required String effectivePkg,
    required double amount,
    required String type,
    required String counterparty,
    DateTime? timestamp,
  }) {
    final utcMs = (timestamp ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    final epochBucket = utcMs ~/ _bucketMs;
    final normCp = counterparty.trim().toLowerCase().replaceAll(_multiSpaceRx, ' ');
    final rawHash = '$effectivePkg|$type|${amount.toStringAsFixed(0)}|$normCp|$epochBucket';
    return sha256.convert(utf8.encode(rawHash)).toString().substring(0, 16);
  }

  static ParsedNotificationResult? parse({
    required String packageName,
    required String title,
    required String body,
    DateTime? timestamp,
  }) {
    final cleanTitle = NotificationTextSanitizer.stripControlChars(title).trim();
    final cleanBody = NotificationTextSanitizer.stripControlChars(body).trim();
    final combinedText = '$cleanTitle $cleanBody'.trim();
    if (combinedText.isEmpty) return null;

    if (NotificationBlacklist.isBlacklisted(combinedText)) return null;
    final footerFreeBody = NotificationTextSanitizer.stripSecurityFooters(cleanBody);
    if (NotificationBlacklist.isNonFinalStatus('$cleanTitle $footerFreeBody')) return null;

    final sanitizedBody = NotificationTextSanitizer.stripBalance(footerFreeBody);
    final pkg = NotificationTextSanitizer.stripControlChars(packageName).toLowerCase().trim();
    final isGmail = GmailBankDetector.isGmailPackage(pkg);
    final gmailKey = isGmail ? GmailBankDetector.detectProviderKey(cleanTitle, sanitizedBody) : null;
    if (isGmail && gmailKey == null) return null;
    final effectivePkg = gmailKey ?? pkg;

    final result = BankNotificationParsers.parseProvider(effectivePkg, cleanTitle, sanitizedBody) ??
        SemanticNotificationClassifier.classify(
          title: cleanTitle,
          body: sanitizedBody,
          parseIdr: BankNotificationParsers.parseIdr,
          isBankProvider: NotificationProviderCatalog.isBankProvider(effectivePkg),
        );

    if (result == null) return null;
    if (result.type != 'income' && result.type != 'expense') return null;
    if (!result.amount.isFinite || result.amount <= 0 || result.amount > NotificationTextSanitizer.maxValidAmount) {
      return null;
    }

    return ParsedNotificationResult(
      amount: result.amount,
      type: result.type,
      counterparty: result.counterparty,
      source: result.source,
      externalRef: computeFingerprint(
        effectivePkg: effectivePkg,
        amount: result.amount,
        type: result.type,
        counterparty: result.counterparty,
        timestamp: timestamp,
      ),
      confidence: result.confidence,
    );
  }
}
