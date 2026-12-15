import 'extended_bank_parsers.dart';
import 'notification_provider_catalog.dart';
import 'notification_text_sanitizer.dart';
import 'parsed_notification.dart';

/// Precompiled provider-specific parsers for major Indonesian banks and e-wallets.
class BankNotificationParsers {
  BankNotificationParsers._();

  static final _seaQris = RegExp(r'(?:Pembayaran\s+QRIS|Pembayaran|Bayar\s+QRIS)\s+(?:sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:di|ke)\s+([^.]+?)(?:\s+berhasil|\s+pada|$|\.)', caseSensitive: false);
  static final _seaDm = RegExp(r'(?:Kamu|Anda)\s+menerima\s+(?:dana|transfer)(?:\s+sebesar)?\s+(?:Rp\.?|IDR)\s*([0-9.,]+)\s+dari\s+(.+?)(?:\s+pada|$|\.)', caseSensitive: false);
  static final _seaInRek = RegExp(r'(?:Kamu|Anda)\s+menerima\s+transfer\s+(?:saldo\s+)?senilai\s+(?:Rp\.?|IDR)\s*([0-9.,]+)(?:\s+ke\s+rekening\s+([0-9]+))?', caseSensitive: false);
  static final _seaVa = RegExp(r'(?:Kamu|Anda)\s+(?:telah|berhasil)\s+(?:melakukan\s+transfer|transfer|mengirim(?:\s+dana|\s+uang)?|membayar)\s+(?:virtual\s+account\s+)?(?:saldo\s+)?(?:sebesar\s+|senilai\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:kepada|ke)\s+(.+?)(?:\s+telah\s+berhasil|\s+berhasil|\s+pada|$|\.)', caseSensitive: false);
  static final _seaOut = RegExp(r'(?:Berhasil\s+transfer|Transfer\s+berhasil|Transfer\s+keluar|Transfer)\s+(?:saldo\s+)?(?:sebesar\s+|senilai\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:ke|kepada)\s+([^.]+?)(?:\s+telah\s+berhasil|\s+berhasil|\s+pada|$|\.)', caseSensitive: false);
  static final _seaIn = RegExp(r'(?:Transfer\s+masuk|Dana\s+masuk|Uang\s+masuk)\s+(?:saldo\s+)?(?:sebesar\s+|senilai\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+dari\s+([^.]+?)(?:\s+ke\s+rekening|\s+telah|\s+pada|$|\.)', caseSensitive: false);
  static final _seaTopUp = RegExp(r'(?:Berhasil\s+top\s+up|Kamu\s+telah\s+melakukan\s+top\s+up|Top\s+up\s+berhasil)\s+(?:saldo\s+)?(.+?)\s+sebesar\s+(?:Rp\.?|IDR)\s*([0-9.,]+)', caseSensitive: false);

  static final _bcaQr1 = RegExp(r'(?:Pembayaran\s+(?:QRIS|QR)|Transaksi\s+(?:QRIS|QR)|Bayar\s+QRIS)\s+(?:sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:di|ke)\s+([^.]+?)(?:\s+berhasil|\s+pada|$|\.)', caseSensitive: false);
  static final _bcaQr2 = RegExp(r'(?:Pembayaran\s+(?:QRIS|QR)|Transaksi\s+(?:QRIS|QR)|Bayar\s+QRIS)\s+(?:di|ke)\s+([^.]+?)\s+(?:sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)', caseSensitive: false);
  static final _bcaOut1 = RegExp(r'(?:m-Transfer|Transfer|Trf)\s+(?:keluar\s+|berhasil[:\s]+)?(?:sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:ke|kepada)\s+([^.]+?)(?:\s+berhasil|\s+pada|$|\.)', caseSensitive: false);
  static final _bcaOut2 = RegExp(r'(?:m-Transfer[:\s]*.*?(?:BERHASIL\s+)?Trf\s+ke|Transfer\s+(?:berhasil\s+)?ke|Kirim\s+uang\s+ke)\s+(?:rekening\s+)?(?:[0-9]+\s+)?([^.]+?)\s+(?:sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)', caseSensitive: false);
  static final _bcaIn1 = RegExp(r'(?:m-Transfer|Transfer|Dana|Uang)\s+masuk\s+(?:sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+dari\s+([^.]+)', caseSensitive: false);
  static final _bcaIn2 = RegExp(r'(?:m-Transfer|Transfer|Dana|Uang)\s+masuk\s+dari\s+([^.]+?)\s+(?:sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)', caseSensitive: false);
  static final _bcaDebit = RegExp(r'(?:Debit\s+rekening|Transaksi\s+debit|Terdebit)\s+.*?(?:sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:di|ke)\s+([^.]+)', caseSensitive: false);

  static final _bluQr = RegExp(r'(?:Pembayaran\s+QRIS|Pembayaran)\s+(?:sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:di|ke)\s+([^.]+?)\s+(?:telah\s+berhasil|berhasil)', caseSensitive: false);
  static final _bluOut = RegExp(r'Transfer\s+(?:sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:ke|kepada)\s+([^.]+?)\s+(?:telah\s+berhasil|berhasil)', caseSensitive: false);
  static final _bluIn = RegExp(r'(?:Kamu\s+menerima\s+transfer|Transfer\s+masuk|Dana\s+masuk)\s+(?:sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+dari\s+([^.]+)', caseSensitive: false);

  static final _mandiriQr = RegExp(r"Transaksi\s+(?:Livin'\s+)?(?:QRIS|QR)\s+(?:sebesar\s+)?(?:IDR|Rp\.?)\s*([0-9.,]+)\s+(?:di|ke)\s+(.+?)\s+berhasil", caseSensitive: false);
  static final _mandiriOut = RegExp(r'(?:Debit\s+rekening\s+\*+[0-9]+|Transfer(?:\s+keluar)?)\s+(?:berhasil!?\s+)?(?:sebesar\s+)?(?:IDR|Rp\.?)\s*([0-9.,]+)\s+(?:ke|kepada)\s+(.+?)(?:\s+berhasil|$|\.)', caseSensitive: false);
  static final _mandiriIn = RegExp(r'(?:Kredit\s+rekening\s+\*+[0-9]+|Transfer\s+masuk|Uang\s+masuk|Dana\s+masuk)\s+(?:sebesar\s+)?(?:IDR|Rp\.?)\s*([0-9.,]+)\s+dari\s+(.+?)(?:\s+berhasil|$|\.)', caseSensitive: false);

  static final _briOut = RegExp(r'Debit\s+(?:Tabungan\s+BRI|Rekening).*?(?:Sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:ke|di)\s+(.+?)(?:\.|$|\s+pada|\s+berhasil)', caseSensitive: false);
  static final _briIn = RegExp(r'Kredit\s+(?:Tabungan\s+BRI|Rekening).*?(?:Sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+dari\s+(.+?)(?:\.|$|\s+pada|\s+berhasil)', caseSensitive: false);
  static final _wondrQr = RegExp(r'Transaksi\s+(?:wondr\s+)?QRIS\s+(?:sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:di|ke)\s+(.+?)\s+berhasil', caseSensitive: false);

  static final _jagoPay = RegExp(r'(?:Kamu|Anda)\s+(?:telah|berhasil)\s+(?:membayar|mengirim(?:\s+uang|\s+dana)?|transfer)\s+(?:sebesar\s+|senilai\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:ke|kepada|di)\s+(.+?)(?:\s+menggunakan|\s+dari\s+kantong|\s+berhasil|\s+pada|$|\.)', caseSensitive: false);
  static final _jagoOut = RegExp(r'(?:Berhasil\s+(?:kirim|transfer|bayar)|Kiriman\s+uang|Transfer\s+keluar|Uang\s+keluar)\s+(?:sebesar\s+|senilai\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:ke|kepada|di)\s+(.+?)(?:\s+dari\s+kantong|\s+berhasil|\s+pada|$|\.)', caseSensitive: false);
  static final _jagoIn = RegExp(r'(?:Kantong\s+[^.]*?\s+menerima|(?:Kamu|Anda)\s+(?:telah\s+)?menerima|Ada\s+uang\s+masuk|Uang\s+masuk|Dana\s+masuk|Transfer\s+masuk)\s+(?:transfer\s+|dana\s+|uang\s+)?(?:sebesar\s+|senilai\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:ke\s+kantong\s+.+?\s+)?dari\s+(.+?)(?:\s+ke\s+kantong|\s+pada|$|\.)', caseSensitive: false);
  static final _jagoInEn = RegExp(r"(?:You(?:'ve|\s+have)?\s+received|Pocket\s+.*?\s+received|.+?\s+Pocket\s+received)\s+(?:Rp\.?|IDR)\s*([0-9.,]+)\s+from\s+(.+?)(?:\s+to\s+|\s+in\s+|$|\.)", caseSensitive: false);

  static final _gopayPay = RegExp(r'Pembayaran\s+(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:ke|di)\s+(.+?)\s+berhasil', caseSensitive: false);
  static final _gopayTx = RegExp(r'Kamu\s+telah\s+transfer\s+(?:Rp\.?|IDR)\s*([0-9.,]+)\s+ke\s+(.+?)(?:\.|$|!)', caseSensitive: false);
  static final _ovoPay = RegExp(r'Berhasil\s+bayar\s+(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:di|ke)\s+(.+?)(?:\.|$|!)', caseSensitive: false);
  static final _danaPay = RegExp(r'Pembayaran\s+berhasil!?\s+(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:ke|di)\s+(.+?)(?:\.|$|!)', caseSensitive: false);
  static final _danaTx = RegExp(r'Kirim\s+uang\s+(?:Rp\.?|IDR)\s*([0-9.,]+)\s+ke\s+(.+?)\s+berhasil', caseSensitive: false);
  static final _spayTopUp = RegExp(r'(?:pengisian\s+saldo|isi\s+saldo)\s+(?:sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)', caseSensitive: false);
  static final _spayPay = RegExp(r'(?:Pembayaran\s+ShopeePay|Pembayaran)\s+(?:sebesar\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:ke\s+([^.]+?)\s+)?berhasil', caseSensitive: false);

  static double parseIdr(String rawAmount) => NotificationTextSanitizer.parseIdr(rawAmount);

  static ParsedNotificationResult? _hit(String raw, String type, String cp) {
    final amt = parseIdr(raw);
    return amt > 0 ? ParsedNotificationResult(amount: amt, type: type, counterparty: cp.trim()) : null;
  }

  static ParsedNotificationResult? _first(String text, List<(RegExp, String, int, int)> rules) {
    for (final (rx, type, amtIdx, cpIdx) in rules) {
      final m = rx.firstMatch(text);
      if (m != null) return _hit(m.group(amtIdx)!, type, m.group(cpIdx)!);
    }
    return null;
  }

  static ParsedNotificationResult? parseProvider(String pkg, String title, String body) {
    final lowTitle = title.toLowerCase();
    final combined = '$title $body';
    final spec = NotificationProviderCatalog.findByPackage(pkg);
    final label = spec?.label;
    if (label == 'SeaBank' || lowTitle.contains('seabank')) {
      return _matchSeaBank(body) ?? _matchSeaBank(combined);
    }
    if (label == 'Bank Jago' || lowTitle.contains('jago')) {
      return _matchJago(body) ?? _matchJago(combined) ?? ExtendedBankParsers.parseBankTopUpOut(combined);
    }
    return switch (label) {
      'blu' => _first(combined, [(_bluQr, 'expense', 1, 2), (_bluOut, 'expense', 1, 2), (_bluIn, 'income', 1, 2)]) ?? ExtendedBankParsers.parseBankTopUpOut(combined),
      'BCA' || 'myBCA' => _first(combined, [(_bcaQr1, 'expense', 1, 2), (_bcaQr2, 'expense', 2, 1), (_bcaOut1, 'expense', 1, 2), (_bcaOut2, 'expense', 2, 1), (_bcaIn1, 'income', 1, 2), (_bcaIn2, 'income', 2, 1), (_bcaDebit, 'expense', 1, 2)]) ?? ExtendedBankParsers.parseBankTopUpOut(combined),
      'Mandiri' => _first(combined, [(_mandiriQr, 'expense', 1, 2), (_mandiriOut, 'expense', 1, 2), (_mandiriIn, 'income', 1, 2)]) ?? ExtendedBankParsers.parseBankTopUpOut(combined),
      'BRI' => _first(combined, [(_briOut, 'expense', 1, 2), (_briIn, 'income', 1, 2)]) ?? ExtendedBankParsers.parseGenericBank(combined, 'BRI'),
      'BNI' => _first(combined, [(_wondrQr, 'expense', 1, 2)]) ?? ExtendedBankParsers.parseGenericBank(combined, 'BNI'),
      'OVO' => _first(combined, [(_ovoPay, 'expense', 1, 2)]) ?? ExtendedBankParsers.parseEwalletExtra(combined, 'OVO'),
      'GoPay' => _first(combined, [(_gopayPay, 'expense', 1, 2), (_gopayTx, 'expense', 1, 2)]) ?? ExtendedBankParsers.parseEwalletExtra(combined, 'GoPay'),
      'DANA' => _first(combined, [(_danaPay, 'expense', 1, 2), (_danaTx, 'expense', 1, 2)]) ?? ExtendedBankParsers.parseEwalletExtra(combined, 'DANA'),
      'ShopeePay' => _parseShopeePay(combined) ?? ExtendedBankParsers.parseEwalletExtra(combined, 'ShopeePay'),
      'LinkAja' => ExtendedBankParsers.parseEwalletExtra(combined, 'LinkAja'),
      _ => ExtendedBankParsers.parseCatalogBank(pkg, combined),
    };
  }

  static ParsedNotificationResult? _matchSeaBank(String text) {
    final direct = _first(text, [(_seaQris, 'expense', 1, 2), (_seaDm, 'income', 1, 2)]);
    if (direct != null) return direct;
    final inRek = _seaInRek.firstMatch(text);
    if (inRek != null) {
      final rek = inRek.group(2);
      return _hit(inRek.group(1)!, 'income', rek != null ? 'Transfer Masuk (Rek. $rek)' : 'Transfer Masuk SeaBank');
    }
    final flow = _first(text, [(_seaVa, 'expense', 1, 2), (_seaOut, 'expense', 1, 2), (_seaIn, 'income', 1, 2)]);
    if (flow != null) return flow;
    final topup = _seaTopUp.firstMatch(text);
    return topup != null ? _hit(topup.group(2)!, 'expense', 'Top Up ${topup.group(1)!.trim()}') : null;
  }

  static ParsedNotificationResult? _matchJago(String text) =>
      _first(text, [(_jagoPay, 'expense', 1, 2), (_jagoOut, 'expense', 1, 2), (_jagoIn, 'income', 1, 2), (_jagoInEn, 'income', 1, 2)]);

  static ParsedNotificationResult? _parseShopeePay(String text) {
    final topup = _spayTopUp.firstMatch(text);
    if (topup != null) return _hit(topup.group(1)!, 'income', 'Isi Saldo ShopeePay');
    final pay = _spayPay.firstMatch(text);
    return pay != null ? _hit(pay.group(1)!, 'expense', pay.group(2)?.trim() ?? 'ShopeePay') : null;
  }
}
