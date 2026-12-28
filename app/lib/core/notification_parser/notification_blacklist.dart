import 'notification_text_sanitizer.dart';

/// Hard-drop filter separating real OTP/auth tokens, non-final/failed statuses,
/// pure marketing promos, and legitimate receipts carrying cashback/PLN token text.
class NotificationBlacklist {
  static final RegExp _strictSecurity = RegExp(
    r'\b('
    r'otp|kode\s+otp|kode\s+verifikasi|verification\s+code|passcode|rahasia|password|kata\s+sandi|token|pin|cvv|cvc|'
    r'jangan\s+berikan|jangan\s+kasih|do\s+not\s+share|jaga\s+kerahasiaan|waspada\s+penipuan|ubah\s+pin|ganti\s+pin|reset\s+password'
    r')\b',
    caseSensitive: false,
  );

  static final RegExp _utilityTokenRx = RegExp(
    r'\btoken\s+(?:listrik|pln|prabayar|air|pdam)\b|\b(?:pln|listrik)\s+token\b',
    caseSensitive: false,
  );

  static final RegExp _hardMarketing = RegExp(
    r'\b('
    r'special\s+offer|penawaran|exclusive\s+deal|hot\s+deal|best\s+deal|'
    r'flash\s+sale|mega\s+sale|cuci\s+gudang|big\s+sale|super\s+sale|gajian\s+sale|payday\s+sale|'
    r'gebyar|undian|giveaway|lucky\s+draw|spin\s*&\s*win|games\s+berhadiah|menangkan|'
    r'ajak\s+teman|undang\s+teman|referral|referal|kode\s+referral|invite\s+friend|invite\s+friends|'
    r'ajukan\s+pinjaman|pinjaman\s+online|pinjol|dana\s+cepat|butuh\s+dana|plafon\s+s\.d|plafon\s+hingga|limit\s+hingga|limit\s+s\.d|'
    r'limit\s+paylater|limit\s+spaylater|limit\s+gopaylater|aktifkan\s+spaylater|aktifkan\s+paylater|aktifkan\s+gopaylater|'
    r'limit\s+kredit|limit\s+belanja|limit\s+pinjaman|cicilan\s+0%|cicilan\s+ringan|'
    r'bunga\s+mulai|bunga\s+rendah|bunga\s+ringan|bunga\s+spesial|bunga\s+hingga|bunga\s+deposito|buka\s+deposito|buka\s+tabungan|investasi\s+mulai|'
    r'mulai\s+dari|starting\s+from|start\s+from|serba\s+rp|cuma\s+rp|hanya\s+rp|cukup\s+bayar|mulai\s+rp|mulai\s+harga|'
    r'hemat\s+hingga|hemat\s+s\.d|hemat\s+s/d|diskon\s+hingga|cashback\s+hingga|cashback\s+s\.d|'
    r'yuk\s+jajan|pesan\s+sekarang|order\s+sekarang|beli\s+sekarang|belanja\s+sekarang|checkout\s+sekarang|check\s+out\s+sekarang|'
    r'buruan|jangan\s+lewatkan|don.t\s+miss|spesial\s+untukmu|khusus\s+untukmu|rekomendasi\s+untukmu|'
    r'iklan|advertisement|sponsored|sponsor'
    r')\b',
    caseSensitive: false,
  );

  static final RegExp _softMarketing = RegExp(
    r'\b(promo|promosi|promotion|diskon|discount|cashback|voucher|kupon|coupon|hadiah|reward|rewards|klaim|claim|bonus|dana\s+cicil|gratis\s+ongkir|free\s+ongkir|bebas\s+ongkir|free\s+shipping)\b',
    caseSensitive: false,
  );

  static final RegExp _nonFinalStatus = RegExp(
    r'\b('
    r'gagal|failed|tidak\s+berhasil|belum\s+berhasil|ditolak|declined|rejected|'
    r'dibatalkan|cancelled|canceled|kadaluarsa|kedaluwarsa|expired|'
    r'menunggu\s+pembayaran|waiting\s+for\s+payment|belum\s+dibayar|unpaid|'
    r'saldo\s+tidak\s+cukup|insufficient\s+(?:balance|funds)|'
    r'permintaan\s+(?:transfer|dana|uang)|meminta\s+(?:transfer|uang)|request(?:ed)?\s+money|'
    r'akan\s+jatuh\s+tempo|jatuh\s+tempo|pengingat\s+tagihan|bill\s+reminder|segera\s+bayar|'
    r'sedang\s+diproses|in\s+progress'
    r')\b',
    caseSensitive: false,
  );

  static final RegExp adPricingAndCondition = RegExp(
    r'(?:'
    r'\b(?:hingga|s\.d|s\/d|up\s+to|maksimal|max\.?|plafon|limit)\s+(?:sebesar\s+)?(?:rp\.?|idr)?\s*[0-9]'
    r'|\b(?:min\.|min|minimal|minimum)\s+(?:belanja|transaksi|pembelian|order|orderan)?\s*(?:rp\.?|idr)?\s*[0-9]'
    r'|\b(?:mulai\s+dari|mulai|starting\s+from|start\s+from|serba|cuma|hanya|cukup\s+bayar)\s+(?:rp\.?|idr)\b'
    r')',
    caseSensitive: false,
  );

  static final RegExp _currencyRx = RegExp(r'(?:rp\.?|idr)\s*[0-9]', caseSensitive: false);
  static final RegExp _completedReceiptRx = RegExp(
    r'\b(?:pembayaran\s+(?:qris|qr|berhasil|sebesar|rp|idr)|berhasil\s+(?:bayar|transfer|kirim|membayar|top\s*up)|'
    r'kirim\s+uang.*?\bberhasil|transaksi\s+.*?\bberhasil|transfer\s+(?:masuk|keluar|berhasil)|dana\s+masuk|uang\s+masuk|'
    r'terdebit|debit\s+rekening|kredit\s+rekening|menerima\s+(?:transfer|dana|uang)|pembelian\s+.*?\bberhasil|'
    r'payment\s+(?:successful|completed)|you(?:\x27ve|\s+have)?\s+received)\b',
    caseSensitive: false,
  );

  static bool _looksLikeCompletedReceipt(String text) =>
      _currencyRx.hasMatch(text) && _completedReceiptRx.hasMatch(text);

  /// True for OTP/PIN/password/CVV security messages (never masked out for AI or logs).
  static bool isStrictSecurity(String text) {
    final cleaned = _looksLikeCompletedReceipt(text)
        ? NotificationTextSanitizer.stripSecurityFooters(text)
        : text;
    final withoutUtilityToken = cleaned.replaceAll(_utilityTokenRx, ' listrik ');
    return _strictSecurity.hasMatch(withoutUtilityToken);
  }

  /// True for failed, cancelled, pending, expired, money-request, or due-reminder notifications.
  static bool isNonFinalStatus(String text) => _nonFinalStatus.hasMatch(text);

  static bool isBlacklisted(String text) {
    if (isStrictSecurity(text)) return true;
    final core = _looksLikeCompletedReceipt(text)
        ? NotificationTextSanitizer.stripSecurityFooters(text)
        : text;
    if (_hardMarketing.hasMatch(core) || adPricingAndCondition.hasMatch(core)) return true;
    if (_softMarketing.hasMatch(core) && !_looksLikeCompletedReceipt(core)) return true;
    return false;
  }
}
