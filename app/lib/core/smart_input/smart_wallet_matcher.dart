import '../../data/database/app_database.dart';
import 'smart_input_rules.dart';

class WalletMatchOutcome {
  final WalletEntry? wallet;
  final List<String> matchedTokens;
  final bool isExplicit;

  const WalletMatchOutcome({
    this.wallet,
    this.matchedTokens = const [],
    this.isExplicit = false,
  });
}

/// Dynamic fuzzy + phonetic wallet matcher for noisy on-device Speech-to-Text.
class SmartWalletMatcher {
  static const Set<String> _genericWords = {
    'rekening', 'bank', 'akun', 'kartu', 'uang', 'saldo',
  };

  static const Set<String> _cashKeys = {'kas', 'tunai', 'cash', 'dompet'};

  static WalletMatchOutcome findBestWallet(
    String text,
    List<WalletEntry> wallets, {
    String? excludeId,
  }) {
    final low = text.toLowerCase();
    final collapsedLow = low.replaceAll(' ', '');
    final inputTokens = RegExp(r'[a-z0-9]+')
        .allMatches(low)
        .map((m) => m.group(0)!)
        .toList();

    WalletEntry? bestWallet;
    int bestScore = 0;
    List<String> bestTokens = const [];

    for (final w in wallets) {
      if (excludeId != null && w.id == excludeId) continue;
      final wName = w.name.trim().toLowerCase();
      if (wName.isEmpty) continue;
      final collapsedWName = wName.replaceAll(RegExp(r'[\s\-_/]+'), '');

      int score = 0;
      final matchedTokens = <String>[];

      if (RegExp(r'\b' + RegExp.escape(wName) + r'\b').hasMatch(low)) {
        score += 100 + wName.length;
        matchedTokens.add(wName);
      }

      final hasBrandKey = SmartInputRules.walletAliases.keys.any(
        (k) => !_cashKeys.contains(k) &&
            (wName.contains(k) || collapsedWName.contains(k)) &&
            (collapsedWName == k || RegExp(r'\b' + RegExp.escape(k) + r'\b').hasMatch(wName) || (k.length >= 4 && collapsedWName.contains(k))),
      );

      for (final entry in SmartInputRules.walletAliases.entries) {
        final key = entry.key;
        if (hasBrandKey && _cashKeys.contains(key)) continue;
        if (!wName.contains(key) && !collapsedWName.contains(key)) continue;
        final matchesWalletKey = collapsedWName == key ||
            RegExp(r'\b' + RegExp.escape(key) + r'\b').hasMatch(wName) ||
            (key.length >= 4 && collapsedWName.contains(key));
        if (!matchesWalletKey) continue;
        for (final alias in entry.value) {
          if (low.contains(alias) && RegExp(r'\b' + RegExp.escape(alias) + r'\b').hasMatch(low)) {
            score += 60 + alias.length;
            matchedTokens.add(alias);
            break;
          }
          if (alias.contains(' ')) {
            final collapsed = alias.replaceAll(' ', '');
            if (collapsed.length >= 3 && collapsedLow.contains(collapsed) && RegExp(r'\b' + RegExp.escape(collapsed) + r'\b').hasMatch(low)) {
              score += 60 + collapsed.length;
              matchedTokens.add(collapsed);
              break;
            }
          }
        }
      }

      final wTokens = wName
          .split(RegExp(r'[\s\-_/]+'))
          .where((t) => t.length >= 3 && !_genericWords.contains(t))
          .toList();

      for (final wToken in wTokens) {
        if (RegExp(r'\b' + RegExp.escape(wToken) + r'\b').hasMatch(low)) {
          score += 30 + wToken.length;
          matchedTokens.add(wToken);
          continue;
        }
        final fuzzyHit = _findFuzzyTokenMatch(wToken, inputTokens);
        if (fuzzyHit != null) {
          score += 22;
          matchedTokens.add(fuzzyHit);
        }
      }

      if (score > bestScore) {
        bestScore = score;
        bestWallet = w;
        bestTokens = matchedTokens;
      }
    }

    if (bestWallet == null || bestScore == 0) return const WalletMatchOutcome();
    return WalletMatchOutcome(
      wallet: bestWallet,
      matchedTokens: bestTokens,
      isExplicit: true,
    );
  }

  static const Set<String> _fuzzyStopWords = {
    'yang', 'dari', 'untuk', 'buat', 'pada', 'dengan', 'pakai', 'beli',
    'bayar', 'makan', 'minum', 'kaos', 'baju', 'kopi', 'uang', 'masuk',
    'keluar', 'sana', 'sini', 'sama', 'tadi', 'hari', 'bulan', 'ribu',
    'juta', 'perak', 'rupiah', 'catat', 'catatan', 'note',
  };

  static String? _findFuzzyTokenMatch(String target, List<String> inputTokens) {
    final targetPhonetic = _phoneticNormalize(target);
    final maxDist = target.length >= 6 ? 2 : (target.length >= 4 ? 1 : 0);

    for (final token in inputTokens) {
      if (token.length < 3 || _genericWords.contains(token) || _fuzzyStopWords.contains(token)) {
        continue;
      }
      if ((token.length - target.length).abs() > maxDist) continue;

      if (_phoneticNormalize(token) == targetPhonetic) return token;
      if (maxDist > 0 && _levenshtein(token, target) <= maxDist) return token;
    }
    return null;
  }

  static String _phoneticNormalize(String s) {
    return s
        .toLowerCase()
        .replaceAll('kh', 'k')
        .replaceAll('ph', 'f')
        .replaceAll('sy', 's')
        .replaceAll('oe', 'u')
        .replaceAll('v', 'f')
        .replaceAll('q', 'k')
        .replaceAll('y', 'i')
        .replaceAll(RegExp(r'(.)\1+'), r'$1');
  }

  static int _levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;

    var prev = List<int>.generate(b.length + 1, (i) => i);
    var curr = List<int>.filled(b.length + 1, 0);

    for (var i = 0; i < a.length; i++) {
      curr[0] = i + 1;
      for (var j = 0; j < b.length; j++) {
        final cost = a.codeUnitAt(i) == b.codeUnitAt(j) ? 0 : 1;
        final del = prev[j + 1] + 1;
        final ins = curr[j] + 1;
        final sub = prev[j] + cost;
        curr[j + 1] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
      }
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[b.length];
  }
}
