import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'bank_notification_parsers.dart';
import 'gmail_bank_detector.dart';
import 'notification_blacklist.dart';
import 'parsed_notification.dart';
import 'semantic_notification_classifier.dart';
import 'notification_text_sanitizer.dart';

export 'parsed_notification.dart';

/// Orchestrates zero-latency on-device push notification parsing with
/// blacklist filtering, bank-specific rules, semantic classification,
/// and SHA-256 deduplication windows.
class NotificationParser {
  /// Main entry point: Parses incoming push notification on-device
  static ParsedNotificationResult? parse({
    required String packageName,
    required String title,
    required String body,
    DateTime? timestamp,
  }) {
    final combinedText = '$title $body'.trim();

    // Stage 1: Security & Marketing Hard-Drop
    if (NotificationBlacklist.isBlacklisted(combinedText)) {
      return null;
    }

    final sanitizedBody = NotificationTextSanitizer.stripBalance(body);
    final pkg = packageName.toLowerCase();
    final isGmail = GmailBankDetector.isGmailPackage(pkg);
    if (isGmail && !GmailBankDetector.isBankReceiptEmail(title, sanitizedBody)) {
      return null;
    }
    final effectivePkg = isGmail ? (GmailBankDetector.detectProviderKey(title, sanitizedBody) ?? pkg) : pkg;

    // Stage 2A: Specific Provider Parser
    ParsedNotificationResult? result = BankNotificationParsers.parseProvider(effectivePkg, title, sanitizedBody);

    // Stage 2B: Universal Semantic Fallback Classifier
    result ??= SemanticNotificationClassifier.classify(
      title: title,
      body: sanitizedBody,
      parseIdr: BankNotificationParsers.parseIdr,
    );

    if (result == null) return null;

    // Stage 3: Deduplication Fingerprint computation
    final timeBucket = (timestamp ?? DateTime.now()).minute;
    final rawHash = '$effectivePkg|${result.amount}|${result.counterparty}|$timeBucket';
    final refHash = sha256.convert(utf8.encode(rawHash)).toString().substring(0, 16);

    return ParsedNotificationResult(
      amount: result.amount,
      type: result.type,
      counterparty: result.counterparty,
      source: result.source,
      externalRef: refHash,
    );
  }
}
