/// Normalizes notification text, strips control/bidi chars, balance clauses, and
/// receipt security footers, extracts ID/EN balance snapshots, and bounds IDR nominals.
class NotificationTextSanitizer {
  NotificationTextSanitizer._();

  static const double maxValidAmount = 1e13;

  static final _controlAndBidiRx = RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F\u202A-\u202E\u2066-\u2069]');
  static final _leadingNonDigitRx = RegExp(r'^[^0-9]+');
  static final _trailingNonDigitRx = RegExp(r'[^0-9]+$');
  static final _digitRx = RegExp(r'\d');
  static final _decimalTailRx = RegExp(r'^(.+)[.,](\d{1,2})$');
  static final _sepRx = RegExp(r'[.,]');

  static final _namedBalanceRx = RegExp(
    r'(?:sisa\s+saldo|saldo\s+akhir|saldo\s+saat\s+ini|saldo\s+anda|saldo\s+tersedia|saldo\s+rekening|'
    r'remaining\s+balance|current\s+balance|available\s+balance|ending\s+balance|new\s+balance|account\s+balance)'
    r'\s*[:=]?\s*(?:sebesar\s+|is\s+)?(?:Rp\.?|IDR)?\s*([0-9][0-9.,]*)',
    caseSensitive: false,
  );
  static final _genericBalanceAssignRx = RegExp(
    r'(?<!pengisian\s)(?<!isi\s)(?<!tambah\s)(?<!top\s?up\s)\b(?:saldo|balance)\s*[:=]\s*(?:sebesar\s+)?(?:Rp\.?|IDR)?\s*([0-9][0-9.,]*)',
    caseSensitive: false,
  );
  static final _genericBalanceSpaceRx = RegExp(
    r'(?<!pengisian\s)(?<!isi\s)(?<!tambah\s)(?<!top\s?up\s)\b(?:saldo|balance)\s+(?:Rp\.?|IDR)\s*[0-9][0-9.,]*',
    caseSensitive: false,
  );
  static final _receiptFooterRx = RegExp(
    r'(?:\.\s*|\n\s*|\s+-\s+|\s+)(?:(?:waspada|hati-hati)\s+penipuan|beware\s+of\s+fraud|'
    r'jangan\s+(?:pernah\s+)?(?:berikan|bagikan|kasih)\s+(?:kode\s+)?(?:otp|pin|password|kata\s+sandi)|'
    r'never\s+share\s+(?:your\s+)?(?:otp|pin|password|passcode)|'
    r'hubungi\s+call\s+center\s+jika\s+tidak\s+merasa)[\s\S]*$',
    caseSensitive: false,
  );

  /// Removes null bytes, ASCII control chars (preserving tab/newline), and Unicode bidi overrides.
  static String stripControlChars(String text) => text.replaceAll(_controlAndBidiRx, '');

  /// Strips trailing boilerplate security disclaimers appended to real transaction receipts.
  static String stripSecurityFooters(String text) => text.replaceAll(_receiptFooterRx, '').trim();

  /// Removes ID & EN balance snapshot clauses so they are never parsed as transaction amount.
  static String stripBalance(String text) => text
      .replaceAll(_namedBalanceRx, '')
      .replaceAll(_genericBalanceAssignRx, '')
      .replaceAll(_genericBalanceSpaceRx, '')
      .trim();

  /// Extracts a bounded non-negative balance snapshot (including explicit 0) if present.
  static double? extractBalance(String text) {
    final clean = stripControlChars(text);
    final m = _namedBalanceRx.firstMatch(clean) ?? _genericBalanceAssignRx.firstMatch(clean);
    final raw = m?.group(1);
    if (raw == null || !_digitRx.hasMatch(raw)) return null;
    final val = parseIdr(raw);
    if (val == 0 && !raw.contains('0')) return null;
    return (val.isFinite && val >= 0 && val <= maxValidAmount) ? val : null;
  }

  /// Parses an IDR nominal string, preserving non-zero 1–2 digit decimals and rejecting overflow/negatives.
  static double parseIdr(String rawAmount) {
    final trimmed = stripControlChars(rawAmount).replaceAll(' ', '');
    if (trimmed.startsWith('-')) return 0.0;
    final cleaned = trimmed.replaceFirst(_leadingNonDigitRx, '').replaceFirst(_trailingNonDigitRx, '');
    if (cleaned.isEmpty) return 0.0;
    final decMatch = _decimalTailRx.firstMatch(cleaned);
    final intPart = (decMatch != null ? decMatch.group(1)! : cleaned).replaceAll(_sepRx, '');
    final fracPart = decMatch?.group(2);
    final normalized = (fracPart != null && int.tryParse(fracPart) != 0) ? '$intPart.$fracPart' : intPart;
    final parsed = double.tryParse(normalized);
    return (parsed != null && parsed.isFinite && parsed >= 0 && parsed <= maxValidAmount) ? parsed : 0.0;
  }
}
