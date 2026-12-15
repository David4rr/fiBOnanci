import 'notification_text_sanitizer.dart';
import 'parsed_notification.dart';

/// Fallback semantic classifier handling arbitrary ID & EN financial notifications.
class SemanticNotificationClassifier {
  static final _explicitAmtRx = RegExp(
    r'(?:Rp\.?|IDR)\s*([0-9]{1,3}(?:[.,][0-9]{3})*(?:[.,][0-9]{1,2})?|[0-9]+)|'
    r'(?:sebesar|senilai|amount|nominal)\s+(?:Rp\.?|IDR)?\s*([0-9]{1,3}(?:[.,][0-9]{3})*(?:[.,][0-9]{1,2})?|[0-9]+)',
    caseSensitive: false,
  );
  static final _negativeExplicitAmtRx = RegExp(r'(?:Rp\.?|IDR|sebesar|senilai|amount|nominal)\s*-\s*[0-9]', caseSensitive: false);
  static final _senderRx = RegExp(
    r'(?:dari|pengirim|from)\s+([^.,\n]+?)(?:\s+(?:pada|sebesar|senilai|ke\s+rekening|ke\s+kantong|ke\s+saldo|ke\s+tabungan|berhasil|telah|sukses)|$|\.)',
    caseSensitive: false,
  );
  static final _recipientRx = RegExp(
    r'(?:ke|kepada|di|to)\s+([^.,\n]+?)(?:\s+(?:sebesar|senilai|pada|menggunakan|dari\s+kantong|dari\s+rekening|berhasil|telah|sukses)|$|\.)',
    caseSensitive: false,
  );
  static final _creditCodeRx = RegExp(r'\bcr(?:[.:]|\s|$)', caseSensitive: false);
  static final _debitCodeRx = RegExp(r'\b(?:db|dr)(?:[.:]|\s|$)', caseSensitive: false);
  static final _topUpRx = RegExp(r'\b(?:top\s*-?\s*up|isi\s+saldo|pengisian\s+saldo)\b', caseSensitive: false);
  static final _topUpInCueRx = RegExp(r'\b(?:menerima\s+top\s*-?\s*up|top\s*-?\s*up\s+(?:masuk|dari)|isi\s+saldo\s+dari|dari\s+bank)\b', caseSensitive: false);

  static const _expenseActionTokens = [
    'pembayaran', 'bayar', 'membayar', 'dibayar', 'debit', 'debited', 'terdebit',
    'terpotong', 'tarik tunai', 'transfer keluar', 'mengirim', 'berhasil kirim',
    'baru aja kirim', 'kirim ke', 'berhasil transfer', 'uang keluar', 'kirim uang',
    'kirim dana', 'pembelian', 'purchase', 'purchased', 'payment', 'paid', 'sent to',
  ];

  static const _strongIncomeTokens = [
    'masuk', 'menerima', 'kredit', 'credit', 'setoran', 'setor tunai',
    'tambah saldo', 'tambah dana', 'penambahan saldo', 'saldo bertambah',
    'add funds', 'add fund', 'added funds', 'funds added', 'fund added',
    'added to', 'ditambahkan', 'terima uang', 'terima dana', 'terima transfer',
    'incoming', 'pemasukan', 'refund', 'pengembalian',
  ];

  static const _expenseTokens = [
    'keluar', 'bayar', 'membayar', 'pembayaran', 'dibayar', 'payment', 'paid',
    'debit', 'debited', 'terdebit', 'terpotong', 'pemotongan', 'potong saldo',
    'saldo terpotong', 'saldo berkurang', 'transfer ke', 'transfer keluar',
    'transfer kepada', 'transfer sebesar', 'kirim uang', 'kirim dana',
    'baru aja kirim', 'kirim rp', 'kirim idr', 'kirim ke', 'mengirim', 'dikirim',
    'terkirim', 'berhasil kirim', 'berhasil transfer', 'transfer berhasil',
    'uang keluar', 'dana keluar', 'sent to', 'send to', 'transferred', 'qris',
    'pembelian', 'purchase', 'purchased', 'belanja di', 'tarik tunai', 'penarikan',
    'withdrawal', 'withdrawn', 'tagihan', 'autodebet', 'auto debit', 'biaya admin',
    'admin fee', 'pengeluaran', 'outgoing', 'transaction',
  ];

  static ParsedNotificationResult? classify({
    required String title,
    required String body,
    required double Function(String) parseIdr,
    bool isBankProvider = false,
  }) {
    final fullText = NotificationTextSanitizer.stripBalance('$title $body');
    final amount = _extractAmount(fullText, parseIdr);
    if (amount <= 0) return null;
    final low = fullText.toLowerCase();

    final hasTopUp = _topUpRx.hasMatch(fullText);
    final isBankTopUpOut = isBankProvider && hasTopUp && !_topUpInCueRx.hasMatch(fullText) && !low.contains('masuk');
    final isEwalletTopUpIn = !isBankProvider && hasTopUp;

    final hasExpenseAction = isBankTopUpOut || _expenseActionTokens.any(low.contains);
    final hasDeposit = low.contains('deposit') && !low.contains('deposito');
    final hasReceived = !hasExpenseAction && (low.contains('diterima') || low.contains('received'));
    final hasIncomeSignal = !isBankTopUpOut && (
      _strongIncomeTokens.any(low.contains) ||
      hasReceived ||
      hasDeposit ||
      isEwalletTopUpIn ||
      _creditCodeRx.hasMatch(low)
    );
    final incomeOverridesExpense = low.contains('menerima') ||
        low.contains('masuk') ||
        low.contains('refund') ||
        isEwalletTopUpIn ||
        low.contains('tambah dana') ||
        low.contains('add funds');
    final isIncome = hasIncomeSignal && (!hasExpenseAction || incomeOverridesExpense);
    final isExpense = isBankTopUpOut || _expenseTokens.any(low.contains) || _debitCodeRx.hasMatch(low);

    if (isIncome) {
      return ParsedNotificationResult(
        amount: amount,
        type: 'income',
        counterparty: _extractSender(fullText, low, title),
        confidence: 0.65,
      );
    }
    if (isExpense) {
      return ParsedNotificationResult(
        amount: amount,
        type: 'expense',
        counterparty: _extractRecipient(fullText, title, isBankTopUpOut),
        confidence: 0.65,
      );
    }
    return null;
  }

  static double _extractAmount(String fullText, double Function(String) parseIdr) {
    if (_negativeExplicitAmtRx.hasMatch(fullText)) return 0.0;
    for (final m in _explicitAmtRx.allMatches(fullText)) {
      final raw = m.group(1) ?? m.group(2);
      if (raw != null) {
        final parsed = parseIdr(raw);
        if (parsed > 0) return parsed;
      }
    }
    return 0.0;
  }

  static String _extractSender(String fullText, String low, String title) {
    final sender = _senderRx.firstMatch(fullText)?.group(1)?.trim() ?? '';
    if (sender.isNotEmpty) return sender;
    if (low.contains('top up') || low.contains('topup') || low.contains('top-up')) return 'Top Up Saldo';
    if (low.contains('isi saldo') || low.contains('pengisian saldo')) return 'Isi Saldo';
    if (low.contains('add funds') || low.contains('add fund') || low.contains('tambah dana')) return 'Add Funds';
    return title.trim();
  }

  static String _extractRecipient(String fullText, String title, bool isBankTopUpOut) {
    final recipient = _recipientRx.firstMatch(fullText)?.group(1)?.trim() ?? '';
    if (recipient.isNotEmpty) return isBankTopUpOut && !recipient.toLowerCase().contains('top up') ? 'Top Up $recipient' : recipient;
    return title.trim();
  }
}
