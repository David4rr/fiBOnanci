import 'notification_provider_catalog.dart';
import 'notification_text_sanitizer.dart';
import 'parsed_notification.dart';

/// Precompiled provider patterns for e-wallet inflows, outgoing bank top-ups,
/// and Indonesian banks routed via [NotificationProviderCatalog].
class ExtendedBankParsers {
  ExtendedBankParsers._();

  static final _bankTopUp1 = RegExp(
    r'(?:Berhasil\s+top\s*-?\s*up|Top\s*-?\s*up\s+berhasil|Pembayaran\s+top\s*-?\s*up|(?:Kamu|Anda)\s+(?:telah|berhasil)\s+(?:melakukan\s+)?top\s*-?\s*up)\s+'
    r'(?:saldo\s+)?([A-Za-z0-9\s]+?)\s+(?:sebesar\s+|senilai\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)',
    caseSensitive: false,
  );
  static final _bankTopUp2 = RegExp(
    r'(?:Berhasil\s+top\s*-?\s*up|Top\s*-?\s*up)\s+(?:sebesar\s+|senilai\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:ke|untuk)\s+([^.!]+)',
    caseSensitive: false,
  );
  static final _ewalletTopUpIn = RegExp(
    r'(?:top\s*-?\s*up(?:\s+saldo)?|isi\s+saldo|pengisian\s+saldo)\s+(?:[A-Za-z]+\s+)?(?:sebesar\s+|senilai\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)(?:\s+dari\s+([^.!]+?))?(?:\s+berhasil|\s+sukses|\s+pada|[.!]|$)',
    caseSensitive: false,
  );
  static final _ewalletRecIn = RegExp(
    r'(?:Kamu\s+(?:baru\s+aja\s+|telah\s+)?menerima|Terima\s+(?:saldo|uang|dana|transfer)|Saldo\s+masuk|Uang\s+masuk|Dana\s+masuk)\s+'
    r'(?:saldo\s+|uang\s+|dana\s+|transfer\s+)?(?:sebesar\s+|senilai\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)(?:\s+dari\s+([^.!]+?))?(?:\s+berhasil|\s+pada|[.!]|$)',
    caseSensitive: false,
  );
  static final _ewalletOut = RegExp(
    r'(?:Berhasil\s+(?:transfer|kirim(?:\s+uang|\s+dana)?|bayar)|Transfer(?:\s+berhasil)?|Pembayaran\s+QRIS)\s+'
    r'(?:sebesar\s+|senilai\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:ke|kepada|di)\s+([^.!]+?)(?:\s+berhasil|\s+sukses|\s+pada|[.!]|$)',
    caseSensitive: false,
  );
  static final _bankQris = RegExp(
    r'(?:Pembayaran|Transaksi|Bayar)\s+(?:[A-Za-z]+\s+)?QRIS\s+(?:sebesar\s+|senilai\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:di|ke)\s+([^.!]+?)(?:\s+(?:telah\s+)?berhasil|\s+sukses|\s+pada|[.!]|$)',
    caseSensitive: false,
  );
  static final _bankOut = RegExp(
    r'(?:Transfer(?:\s+(?:keluar|berhasil))?|Berhasil\s+(?:transfer|kirim(?:\s+dana|\s+uang)?|bayar)|Transaksi\s+debit|Debit\s+rekening|Uang\s+keluar|Dana\s+keluar|Pembayaran(?:\s+VA|\s+tagihan|\s+virtual\s+account)?|Pembelian)\s+'
    r'(?:[A-Za-z0-9\s*]+?\s+)?(?:sebesar\s+|senilai\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:ke|kepada|di|untuk)\s+([^.!]+?)(?:\s+(?:telah\s+)?berhasil|\s+sukses|\s+pada|[.!]|$)',
    caseSensitive: false,
  );
  static final _bankIn = RegExp(
    r'(?:Transfer\s+masuk|Dana\s+masuk|Uang\s+masuk|Kredit\s+rekening|Setoran\s+masuk|(?:Kamu|Anda)\s+(?:telah\s+)?menerima\s+(?:transfer|dana|uang))\s+'
    r'(?:[A-Za-z0-9\s*]+?\s+)?(?:sebesar\s+|senilai\s+)?(?:Rp\.?|IDR)\s*([0-9.,]+)(?:\s+dari\s+([^.!]+?))?(?:\s+(?:telah\s+)?berhasil|\s+sukses|\s+pada|[.!]|$)',
    caseSensitive: false,
  );
  static final _enOut = RegExp(
    r'(?:You\s+(?:paid|sent|transferred)|Payment\s+of|Debited)\s+(?:Rp\.?|IDR)\s*([0-9.,]+)\s+(?:to|at)\s+([^.!]+?)(?:\s+(?:succeeded|completed|on)|[.!]|$)',
    caseSensitive: false,
  );
  static final _enIn = RegExp(
    r"(?:You(?:'ve|\s+have)?\s+received|Credited|Incoming\s+transfer\s+of)\s+(?:Rp\.?|IDR)\s*([0-9.,]+)\s+from\s+([^.!]+?)(?:\s+on|[.!]|$)",
    caseSensitive: false,
  );

  static ParsedNotificationResult? _valid(String rawAmt, String type, String cp) {
    final amt = NotificationTextSanitizer.parseIdr(rawAmt);
    return amt > 0 ? ParsedNotificationResult(amount: amt, type: type, counterparty: cp.trim()) : null;
  }

  static ParsedNotificationResult? parseBankTopUpOut(String text) {
    final m1 = _bankTopUp1.firstMatch(text);
    if (m1 != null) return _valid(m1.group(2)!, 'expense', 'Top Up ${m1.group(1)!.trim()}');
    final m2 = _bankTopUp2.firstMatch(text);
    return m2 != null ? _valid(m2.group(1)!, 'expense', 'Top Up ${m2.group(2)!.trim()}') : null;
  }

  static ParsedNotificationResult? parseEwalletExtra(String text, String providerLabel) {
    final topupIn = _ewalletTopUpIn.firstMatch(text);
    if (topupIn != null) {
      final src = topupIn.group(2)?.trim() ?? '';
      return _valid(topupIn.group(1)!, 'income', src.isNotEmpty ? 'Top Up dari $src' : 'Isi Saldo $providerLabel');
    }
    final recIn = _ewalletRecIn.firstMatch(text);
    if (recIn != null) {
      final src = recIn.group(2)?.trim() ?? '';
      return _valid(recIn.group(1)!, 'income', src.isNotEmpty ? src : providerLabel);
    }
    final out = _ewalletOut.firstMatch(text);
    return out != null ? _valid(out.group(1)!, 'expense', out.group(2)!) : null;
  }

  static ParsedNotificationResult? parseGenericBank(String text, String bankName) {
    final topUp = parseBankTopUpOut(text);
    if (topUp != null) return topUp;
    final qris = _bankQris.firstMatch(text);
    if (qris != null) return _valid(qris.group(1)!, 'expense', qris.group(2)!);
    final out = _bankOut.firstMatch(text);
    if (out != null) return _valid(out.group(1)!, 'expense', out.group(2)!);
    final inc = _bankIn.firstMatch(text);
    if (inc != null) {
      final src = inc.group(2)?.trim() ?? '';
      return _valid(inc.group(1)!, 'income', src.isNotEmpty ? src : bankName);
    }
    final enOut = _enOut.firstMatch(text);
    if (enOut != null) return _valid(enOut.group(1)!, 'expense', enOut.group(2)!);
    final enIn = _enIn.firstMatch(text);
    return enIn != null ? _valid(enIn.group(1)!, 'income', enIn.group(2)!) : null;
  }

  static ParsedNotificationResult? parseCatalogBank(String pkg, String combined) {
    final spec = NotificationProviderCatalog.findByPackage(pkg);
    if (spec == null || !spec.useGenericBankParser) return null;
    return parseGenericBank(combined, spec.label);
  }
}
