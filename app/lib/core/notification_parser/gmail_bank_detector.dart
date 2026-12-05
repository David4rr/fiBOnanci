/// Detects Indonesian bank/e-wallet providers inside Gmail push notifications.
class GmailBankDetector {
  static const Set<String> gmailPackages = {
    'com.google.android.gm',
    'com.google.android.gm.lite',
  };

  static bool isGmailPackage(String pkg) => gmailPackages.contains(pkg.toLowerCase());

  static const List<(String, List<String>)> _providerKeywords = [
    ('seabank', ['seabank', 'sea bank']),
    ('bcadigital', ['blu by bca', 'bca digital', 'bluaccount']),
    ('bca', ['mybca', 'bca', 'klikbca']),
    ('mandiri', ["livin'", 'livin', 'mandiri', 'bank mandiri']),
    ('jago', ['bank jago', 'jago']),
    ('brimo', ['brimo', 'bank bri', 'bri ']),
    ('wondr', ['wondr', 'bank bni', 'bni ']),
    ('bsi', ['bsi mobile', 'byond', 'bank syariah indonesia']),
    ('cimb', ['octo mobile', 'octo clicks', 'cimb niaga']),
    ('permata', ['permatamobile', 'permata bank', 'bank permata']),
    ('danamon', ['d-bank', 'danamon']),
    ('jenius', ['jenius', 'btpn']),
    ('neobank', ['neobank', 'bank neo']),
    ('superbank', ['superbank']),
    ('krom', ['krom bank']),
    ('allo', ['allo bank', 'allobank']),
    ('linebank', ['line bank']),
    ('banksaqu', ['bank saqu']),
    ('flip', ['flip.id', 'flip']),
    ('gopay', ['gopay']),
    ('ovo', ['ovo']),
    ('dana', ['dana indonesia', 'saldo dana']),
    ('shopeepay', ['shopeepay']),
    ('linkaja', ['linkaja']),
  ];

  static String? detectProviderKey(String title, String body) {
    final low = '$title $body'.toLowerCase();
    for (final (key, tokens) in _providerKeywords) {
      if (tokens.any(low.contains)) return key;
    }
    return null;
  }

  static bool isBankReceiptEmail(String title, String body) => detectProviderKey(title, body) != null;
}
