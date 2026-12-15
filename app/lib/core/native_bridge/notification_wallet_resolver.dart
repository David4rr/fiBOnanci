import 'package:drift/drift.dart';

import '../../data/database/app_database.dart';
import '../notification_parser/gmail_bank_detector.dart';
import '../notification_parser/notification_provider_catalog.dart';

/// Resolves the appropriate existing wallet for an incoming notification.
class NotificationWalletResolver {
  NotificationWalletResolver._();

  static final _nonDigitRx = RegExp(r'[^0-9]');
  static final _destPrefixRx = RegExp(
    r'\b(?:ke|kepada|to|tujuan)\s+(?:rekening\s+|rek\.?\s*|no\.?\s*rek\s*)?(?:\*+|\.{2,}|x+)?\s*$',
    caseSensitive: false,
  );
  static final _srcPrefixRx = RegExp(
    r'\b(?:dari|from|asal)\s+(?:rekening\s+|rek\.?\s*|no\.?\s*rek\s*)?(?:\*+|\.{2,}|x+)?\s*$',
    caseSensitive: false,
  );
  static final Map<String, RegExp> _wordBoundaryCache = {};

  static Future<WalletEntry?> resolve({
    required AppDatabase db,
    required String pkg,
    required String title,
    required String text,
    String? activeProfileId,
    String? txType,
  }) async {
    final wallets = await (db.select(db.wallets)..where((t) => t.isDeleted.equals(false))).get();
    if (wallets.isEmpty) return null;

    final isGmail = GmailBankDetector.isGmailPackage(pkg);
    final effectivePkg = isGmail ? (GmailBankDetector.detectProviderKey(title, text) ?? pkg) : pkg;
    final lowText = '$title $text'.toLowerCase();
    final knownProvider = NotificationProviderCatalog.findByPackage(effectivePkg);

    final effectiveProfileId = activeProfileId ?? (await db.getActiveProfile())?.id;

    // Tier 1: Account-number match scoped to the sender's provider/rules for known banks.
    if (knownProvider != null) {
      final ruleWalletIds = await _ruleWalletIds(db, pkg, effectivePkg);
      final scoped = wallets
          .where((w) => ruleWalletIds.contains(w.id) || _walletMatchesTokens(w, knownProvider.walletTokens))
          .toList();
      final scopedAcc = _matchAccountNumber(scoped, lowText, txType: txType);
      if (scopedAcc != null) return scopedAcc;
    } else if (!isGmail) {
      final accMatch = _matchAccountNumber(wallets, lowText, txType: txType);
      if (accMatch != null) return accMatch;
    }

    // Tier 2: Explicit user-configured notification rule (active profile prioritized).
    for (final candidatePkg in {pkg, effectivePkg}) {
      if (effectiveProfileId != null) {
        final rule = await db.getNotificationRuleForPackage(candidatePkg, profileId: effectiveProfileId);
        final matched = rule == null ? null : wallets.where((w) => w.id == rule.walletId).firstOrNull;
        if (matched != null) return matched;
      }
      final general = await db.getNotificationRuleForPackage(candidatePkg);
      final matched = general == null ? null : wallets.where((w) => w.id == general.walletId).firstOrNull;
      if (matched != null) return matched;
    }

    // Tier 3: Provider token heuristic derived from NotificationProviderCatalog.
    final profileWallets = effectiveProfileId != null
        ? wallets.where((w) => w.profileId == effectiveProfileId).toList()
        : <WalletEntry>[];
    final searchPool = profileWallets.isNotEmpty ? profileWallets : wallets;

    final providerMatch = _matchProvider(effectivePkg, lowText, searchPool);
    if (providerMatch != null) return providerMatch;
    if (profileWallets.isNotEmpty) {
      final globalMatch = _matchProvider(effectivePkg, lowText, wallets);
      if (globalMatch != null) return globalMatch;
    }

    if (knownProvider != null || isGmail) return null;

    // Tier 4: Unmapped custom packages require a whole-word wallet name match.
    return _matchWalletNameBoundary(searchPool, lowText) ?? _matchWalletNameBoundary(wallets, lowText);
  }

  static Future<Set<String>> _ruleWalletIds(AppDatabase db, String pkg, String effectivePkg) async {
    final ids = <String>{};
    for (final candidate in {pkg, effectivePkg}) {
      final r = await db.getNotificationRuleForPackage(candidate);
      if (r != null) ids.add(r.walletId);
    }
    final lowCandidates = {pkg.toLowerCase(), effectivePkg.toLowerCase()};
    final allRules = await (db.select(db.notificationRules)
          ..where((t) => t.isEnabled.equals(true) & t.isDeleted.equals(false)))
        .get();
    for (final r in allRules) {
      if (lowCandidates.contains(r.packageName.toLowerCase())) ids.add(r.walletId);
    }
    return ids;
  }

  static WalletEntry? _matchWalletNameBoundary(List<WalletEntry> list, String lowText) {
    for (final w in list) {
      final name = w.name.trim().toLowerCase();
      if (name.length < 2) continue;
      final rx = _wordBoundaryCache.putIfAbsent(
        name,
        () => RegExp(r'(?:^|\b)' + RegExp.escape(name) + r'(?:\b|$)', caseSensitive: false),
      );
      if (rx.hasMatch(lowText)) return w;
    }
    return null;
  }

  /// Matches explicit account number/suffix while rejecting counterparty-side accounts
  /// (never debit a `ke rekening` target on expense or credit a `dari rekening` sender on income).
  static WalletEntry? _matchAccountNumber(List<WalletEntry> wallets, String lowText, {String? txType}) {
    for (final w in wallets) {
      final acc = w.accountNumber?.replaceAll(_nonDigitRx, '') ?? '';
      if (acc.length < 3) continue;
      final hit = _findAccountHit(acc, lowText);
      if (hit == null) continue;
      final before = lowText.substring(0, hit.start);
      if (txType == 'expense' && _destPrefixRx.hasMatch(before)) continue;
      if (txType == 'income' && _srcPrefixRx.hasMatch(before)) continue;
      if (txType == null && _destPrefixRx.hasMatch(before)) continue;
      return w;
    }
    return null;
  }

  static RegExpMatch? _findAccountHit(String acc, String lowText) {
    if (acc.length >= 5) {
      final idx = lowText.indexOf(acc);
      if (idx != -1) return RegExp(RegExp.escape(acc)).firstMatch(lowText);
    }
    final suffix = acc.length >= 4 ? acc.substring(acc.length - 4) : acc;
    if (!lowText.contains(suffix)) return null;
    return RegExp('(?:rekening|rek\\.?|a\\/c|account|no\\.?\\s*rek)\\s*(?:\\*+|\\.{2,}|x+)?\\s*$suffix').firstMatch(lowText) ??
        RegExp('(?:\\*+|\\.{2,}|x+)$suffix').firstMatch(lowText);
  }

  static bool _walletMatchesTokens(WalletEntry w, List<String> walletTokens) {
    final low = w.name.toLowerCase();
    final compact = low.replaceAll(' ', '');
    return walletTokens.any((k) => low.contains(k) || compact.contains(k));
  }

  static WalletEntry? _matchProvider(String pkg, String lowText, List<WalletEntry> list) {
    final spec = NotificationProviderCatalog.findByPackage(pkg);
    if (spec != null) return list.where((w) => _walletMatchesTokens(w, spec.walletTokens)).firstOrNull;
    for (final entry in NotificationProviderCatalog.entries) {
      if (entry.walletTokens.any(lowText.contains)) {
        final match = list.where((w) => _walletMatchesTokens(w, entry.walletTokens)).firstOrNull;
        if (match != null) return match;
      }
    }
    return null;
  }
}
