/// Detects Indonesian bank/e-wallet providers inside Gmail push notifications.
class GmailBankDetector {
  static const Set<String> gmailPackages = {
    'com.google.android.gm',
    'com.google.android.gm.lite',
  };

  static bool isGmailPackage(String pkg) => gmailPackages.contains(pkg.toLowerCase());

  static final List<(String, RegExp)> _providerPatterns = [
    ('seabank', RegExp(r'\bsea\s?bank\b', caseSensitive: false)),
    ('bcadigital', RegExp(r'\b(?:blu\s+by\s+bca|bca\s+digital|bluaccount|blu)\b', caseSensitive: false)),
    ('bca', RegExp(r'\b(?:mybca|klikbca|bca)\b', caseSensitive: false)),
    ('mandiri', RegExp(r"\b(?:livin'?|bank\s+mandiri|mandiri)\b", caseSensitive: false)),
    ('jago', RegExp(r'\b(?:bank\s+jago|jago)\b', caseSensitive: false)),
    ('brimo', RegExp(r'\b(?:brimo|bank\s+bri|bri)\b', caseSensitive: false)),
    ('wondr', RegExp(r'\b(?:wondr|bank\s+bni|bni)\b', caseSensitive: false)),
    ('bsi', RegExp(r'\b(?:bsi\s+mobile|byond|bank\s+syariah\s+indonesia)\b', caseSensitive: false)),
    ('cimb', RegExp(r'\b(?:octo\s+mobile|octo\s+clicks|cimb\s+niaga)\b', caseSensitive: false)),
    ('permata', RegExp(r'\b(?:permatamobile|permata\s+me|permata\s+bank|bank\s+permata)\b', caseSensitive: false)),
    ('danamon', RegExp(r'\b(?:d-bank|danamon)\b', caseSensitive: false)),
    ('jenius', RegExp(r'\b(?:jenius|btpn|smbc\s+indonesia)\b', caseSensitive: false)),
    ('neobank', RegExp(r'\b(?:neobank|bank\s+neo)\b', caseSensitive: false)),
    ('superbank', RegExp(r'\bsuperbank\b', caseSensitive: false)),
    ('krom', RegExp(r'\bkrom\s+bank\b', caseSensitive: false)),
    ('allo', RegExp(r'\b(?:allo\s+bank|allobank)\b', caseSensitive: false)),
    ('linebank', RegExp(r'\bline\s+bank\b', caseSensitive: false)),
    ('banksaqu', RegExp(r'\bbank\s+saqu\b', caseSensitive: false)),
    ('flip', RegExp(r'\bflip(?:\.id)?\b', caseSensitive: false)),
    ('gopay', RegExp(r'\bgopay\b', caseSensitive: false)),
    ('ovo', RegExp(r'\bovo\b', caseSensitive: false)),
    ('dana', RegExp(r'\b(?:dana\s+indonesia|saldo\s+dana)\b', caseSensitive: false)),
    ('shopeepay', RegExp(r'\bshopeepay\b', caseSensitive: false)),
    ('linkaja', RegExp(r'\blinkaja\b', caseSensitive: false)),
  ];

  static String? detectProviderKey(String title, String body) {
    final combined = '$title $body';
    for (final (key, rx) in _providerPatterns) {
      if (rx.hasMatch(combined)) return key;
    }
    return null;
  }

  static bool isBankReceiptEmail(String title, String body) => detectProviderKey(title, body) != null;
}
