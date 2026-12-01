import '../../data/database/app_database.dart';

/// Resolves the appropriate existing wallet for an incoming notification.
class NotificationWalletResolver {
  static Future<WalletEntry?> resolve({
    required AppDatabase db,
    required String pkg,
    required String title,
    required String text,
    String? activeProfileId,
  }) async {
    final wallets = await (db.select(db.wallets)..where((t) => t.isDeleted.equals(false))).get();
    if (wallets.isEmpty) return null;

    final lowText = '$title $text'.toLowerCase();

    // 1. Tier 1: Matching Account Number (Suffix or Exact Number) across all profiles
    final accMatch = _matchAccountNumber(wallets, lowText);
    if (accMatch != null) return accMatch;

    final activeProf = activeProfileId != null ? null : await db.getActiveProfile();
    final effectiveProfileId = activeProfileId ?? activeProf?.id;

    // 2. Tier 2: Check user-configured notification rule
    if (effectiveProfileId != null) {
      final rule = await db.getNotificationRuleForPackage(pkg, profileId: effectiveProfileId);
      if (rule != null) {
        final matched = wallets.where((w) => w.id == rule.walletId).firstOrNull;
        if (matched != null) return matched;
      }
    }

    final generalRule = await db.getNotificationRuleForPackage(pkg);
    if (generalRule != null) {
      final matched = wallets.where((w) => w.id == generalRule.walletId).firstOrNull;
      if (matched != null) return matched;
    }

    // 3. Tier 3: Keyword / Provider Heuristic (prioritizing active profile)
    final profileWallets = effectiveProfileId != null
        ? wallets.where((w) => w.profileId == effectiveProfileId).toList()
        : <WalletEntry>[];
    final searchPool = profileWallets.isNotEmpty ? profileWallets : wallets;

    final providerMatch = _matchProvider(pkg, lowText, searchPool);
    if (providerMatch != null) return providerMatch;

    // Fallback search across all wallets if not found in profileWallets
    if (profileWallets.isNotEmpty) {
      final globalProviderMatch = _matchProvider(pkg, lowText, wallets);
      if (globalProviderMatch != null) return globalProviderMatch;
    }

    // If the package belongs to a known provider (e.g. ShopeePay, BCA, GoPay)
    // and the user has no matching wallet or rule for it, do NOT auto-create
    // a wallet or fall back to an unrelated wallet (e.g. via counterparty text).
    if (_isKnownProviderPackage(pkg)) {
      return null;
    }

    // 4. For unmapped custom packages, check if notification text names a wallet
    for (final w in searchPool) {
      if (lowText.contains(w.name.toLowerCase())) return w;
    }
    for (final w in wallets) {
      if (lowText.contains(w.name.toLowerCase())) return w;
    }

    return null;
  }

  static bool _isKnownProviderPackage(String pkg) {
    final lowPkg = pkg.toLowerCase();
    return _kProviders.any((entry) => entry.$1.any(lowPkg.contains));
  }

  static WalletEntry? _matchAccountNumber(List<WalletEntry> wallets, String lowText) {
    for (final w in wallets) {
      final acc = w.accountNumber?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';
      if (acc.length >= 3) {
        // Full exact account number match
        if (acc.length >= 5 && lowText.contains(acc)) {
          return w;
        }
        // Last 4 digits suffix match (e.g. *1234, ...1234, rek 1234)
        final suffix = acc.length >= 4 ? acc.substring(acc.length - 4) : acc;
        final patterns = [
          RegExp('(?:rekening|rek\\.?|a\\/c|account|no\\.?\\s*rek)\\s*(?:\\*+|\\.{2,}|x+)?\\s*$suffix'),
          RegExp('(?:\\*+|\\.{2,}|x+)$suffix'),
        ];
        for (final p in patterns) {
          if (p.hasMatch(lowText)) return w;
        }
      }
    }
    return null;
  }

  static const List<(List<String>, List<String>)> _kProviders = [
    (['seabank', 'bke', 'digitalbank', 'sea.bank'], ['seabank', 'sea bank']),
    (['bcadigital', 'blu'], ['blu']),
    (['mybca'], ['mybca', 'bca']),
    (['bca'], ['bca']),
    (['mandiri', 'livin'], ['mandiri', 'livin']),
    (['jago'], ['jago']),
    (['krom'], ['krom']),
    (['brimo', 'bri'], ['bri', 'brimo']),
    (['wondr', 'bni'], ['bni', 'wondr']),
    (['bsi', 'byond'], ['bsi', 'byond']),
    (['bnc', 'neobank', 'bankneo'], ['neo', 'bnc']),
    (['btpn', 'jenius'], ['jenius', 'btpn']),
    (['allo'], ['allo']),
    (['linebank'], ['line']),
    (['superbank', 'bankfama'], ['superbank']),
    (['cimb', 'octo'], ['cimb', 'octo']),
    (['permata'], ['permata']),
    (['danamon', 'dbank'], ['danamon', 'd-bank', 'dbank']),
    (['banksaqu'], ['saqu']),
    (['flip'], ['flip']),
    (['ovo'], ['ovo']),
    (['dana'], ['dana']),
    (['gojek', 'gopay'], ['gopay', 'gojek']),
    (['shopee'], ['shopee']),
    (['mwallet', 'linkaja'], ['linkaja']),
  ];

  static WalletEntry? _matchProvider(String pkg, String lowText, List<WalletEntry> list) {
    final lowPkg = pkg.toLowerCase();
    for (final (pkgTokens, walletTokens) in _kProviders) {
      if (pkgTokens.any(lowPkg.contains)) {
        return list.where((w) => walletTokens.any((k) => w.name.toLowerCase().contains(k) || w.name.toLowerCase().replaceAll(' ', '').contains(k))).firstOrNull;
      }
    }
    for (final (_, walletTokens) in _kProviders) {
      if (walletTokens.any(lowText.contains)) {
        final match = list.where((w) => walletTokens.any((k) => w.name.toLowerCase().contains(k))).firstOrNull;
        if (match != null) return match;
      }
    }
    return null;
  }
}
