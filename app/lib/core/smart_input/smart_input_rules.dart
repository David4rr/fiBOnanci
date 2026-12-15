/// Centralized Indonesian NLP vocabulary and regex classifiers
/// for Voice Speech-to-Text and smart text input.
class SmartInputRules {
  static const Map<String, List<String>> walletAliases = {
    'kas': ['kas tunai', 'gas tunai', 'khas tunai', 'kas', 'uang tunai', 'tunai', 'cash', 'uang cash', 'dompet tunai'],
    'tunai': ['kas tunai', 'gas tunai', 'khas tunai', 'uang tunai', 'tunai', 'kas', 'cash', 'uang cash', 'dompet tunai'],
    'cash': ['uang cash', 'cash', 'kas tunai', 'uang tunai', 'tunai', 'kas', 'dompet tunai'],
    'dompet': ['dompet tunai', 'kas tunai', 'uang tunai', 'tunai', 'cash'],
    'bca': ['mybca', 'klikbca', 'be ce a', 'b c a', 'be ca', 'bca', 'tahapan'],
    'blu': ['bca digital', 'blu'],
    'mandiri': ['livin', 'li fin', 'lefin', 'mandiri'],
    'bri': ['brimo', 'bri mo', 'be er i', 'b r i', 'bri'],
    'bni': ['wondr', 'be en i', 'b n i', 'bni'],
    'jago': ['bank jago', 'jago'],
    'seabank': ['sea bank', 'si bank', 'ce bank', 'sibank', 'sibeng', 'seabank'],
    'gopay': ['go pay', 'go pe', 'gope', 'gopay', 'gojek'],
    'ovo': ['ovo'],
    'dana': ['dana'],
    'shopeepay': ['shopee pay', 'so pi pey', 'shopi pey', 'shopi', 'shopeepay'],
    'linkaja': ['link aja', 'link a ja', 'linkaja'],
    'jenius': ['jeniyus', 'jenius', 'btpn'],
    'allo': ['allo bank', 'allo'],
    'bsi': ['byond', 'be es i', 'b s i', 'bsi'],
  };

  static const Map<String, List<String>> categoryRules = {
    'makanan': ['makan', 'minum', 'kopi', 'coffee', 'cafe', 'resto', 'warung', 'nasi', 'ayam', 'bakso', 'mie', 'gofood', 'grabfood', 'shopeefood', 'starbucks', 'kenangan', 'fore', 'roti', 'snack', 'sarapan', 'dinner', 'lunch'],
    'transportasi': ['bensin', 'pertamina', 'pertamax', 'pertalite', 'shell', 'parkir', 'tol', 'gojek', 'goride', 'gocar', 'grab', 'uber', 'kereta', 'krl', 'mrt', 'lrt', 'busway', 'transjakarta', 'tiket', 'taksi'],
    'belanja': ['belanja', 'indomaret', 'alfamart', 'alfamidi', 'superindo', 'hypermart', 'tokopedia', 'shopee', 'lazada', 'tiktok', 'baju', 'sepatu', 'sabun', 'minimarket', 'supermarket', 'mall'],
    'tagihan': ['listrik', 'pln', 'pdam', 'air', 'wifi', 'indihome', 'biznet', 'pulsa', 'paket data', 'telkomsel', 'xl', 'indosat', 'bpjs', 'pajak', 'tagihan', 'cicilan', 'kredit'],
    'hiburan': ['netflix', 'spotify', 'youtube', 'bioskop', 'xxi', 'cgv', 'game', 'steam', 'playstation', 'konser', 'liburan', 'hotel', 'hiburan'],
    'kesehatan': ['obat', 'apotek', 'kimia farma', 'k24', 'rs', 'rumah sakit', 'dokter', 'klinik', 'halodoc', 'vitamin', 'medis', 'lab'],
    'pendidikan': ['buku', 'gramedia', 'kursus', 'udemy', 'coursera', 'sekolah', 'kuliah', 'ukt', 'spp', 'seminar'],
    'gaji': ['gaji', 'gajian', 'salary', 'payroll', 'upah', 'thr', 'tunjangan', 'pendapatan', 'pemasukan', 'penghasilan', 'honor', 'pesangon'],
    'bonus': ['bonus', 'freelance', 'proyek', 'project', 'komisi', 'insentif', 'hadiah', 'reward', 'tips', 'jualan', 'dagang', 'laba', 'untung', 'profit', 'omset', 'omzet', 'cashback', 'refund'],
    'investasi': ['dividen', 'bunga', 'investasi', 'reksadana', 'saham', 'bibit', 'ajaib', 'deposito', 'emas', 'crypto', 'kripto'],
  };

  static String detectTransactionType(String text) {
    final low = text.toLowerCase();
    final hasIncomingNotice = low.contains('terima transfer') ||
        low.contains('dapat transfer') ||
        low.contains('dapet transfer') ||
        low.contains('transferan masuk') ||
        low.contains('ada transfer');

    final hasTwoWayTransfer = !hasIncomingNotice &&
        (low.contains('transfer antar') ||
            low.contains('pindah dana') ||
            low.contains('pindah saldo') ||
            RegExp(r'\b(transfer|tf|t\s+f|te\s+ef|pindah|kirim|tarik|isi\s*saldo|top\s*up|topup)\b.*\bdari\b.*\bke\b').hasMatch(low) ||
            RegExp(r'\b(transfer|tf|t\s+f|te\s+ef|pindah|kirim|tarik|isi\s*saldo|top\s*up|topup)\b.*\bke\b.*\bdari\b').hasMatch(low) ||
            RegExp(r'\b(?:transfer|tf|t\s+f|te\s+ef|pindah(?:\s+saldo|\s+dana)?|kirim)\s+(?!ke\b|dari\b)[a-z0-9\s]+?\s+ke\s+[a-z0-9\s]+').hasMatch(low) ||
            RegExp(r'\b(?:top\s*up|topup|isi\s*(?:saldo)?)\b\s+[a-z0-9]+\s+(?:dari|pakai|lewat|via)\s+[a-z0-9]+').hasMatch(low));
    if (hasTwoWayTransfer) return 'transfer';

    const expenseActions = [
      'pengeluaran', 'keluar', 'uang keluar', 'dana keluar', 'biaya',
      'beli', 'membeli', 'bayar', 'membayar', 'belanja', 'habis', 'ongkir',
      'jajan', 'makan', 'minum', 'langganan', 'cicilan', 'sewa', 'checkout',
      'tarik tunai', 'sedekah', 'donasi', 'zakat',
    ];
    final hasExpenseVerb = expenseActions.any((k) => RegExp(r'\b' + k + r'\b').hasMatch(low));

    const incomeKw = [
      'gaji', 'gajian', 'salary', 'payroll', 'upah', 'honor', 'tunjangan', 'thr',
      'pesangon', 'pemasukan', 'pendapatan', 'penghasilan', 'omset', 'omzet',
      'mendapat', 'mendapatkan', 'dapat', 'dapet', 'menerima', 'terima',
      'diterima', 'uang masuk', 'dana masuk', 'saldo masuk', 'transferan masuk',
      'transfer masuk', 'masuk ke', 'masuk di', 'masuk rekening', 'ditransfer',
      'bonus', 'insentif', 'komisi', 'tips', 'freelance', 'proyek', 'side job',
      'jualan', 'penjualan', 'laba', 'untung', 'profit', 'dividen', 'bunga bank',
      'bunga deposito', 'imbal hasil', 'hadiah', 'reward', 'menang', 'giveaway',
      'doorprize', 'cashback', 'refund', 'reimburse', 'reimbursement', 'klaim',
      'cair', 'pencairan', 'dikasih', 'kiriman',
    ];
    final hasIncomeKw = incomeKw.any((k) => RegExp(r'\b' + k + r'\b').hasMatch(low));

    if (hasIncomeKw && !hasExpenseVerb) return 'income';
    if (hasIncomeKw && hasExpenseVerb) {
      if (low.contains('cashback') || low.contains('refund') || low.contains('reimburse')) {
        return (low.startsWith('beli') || low.startsWith('bayar')) ? 'expense' : 'income';
      }
      final firstInc = incomeKw
          .map((k) => RegExp(r'\b' + k + r'\b').firstMatch(low)?.start)
          .whereType<int>()
          .fold<int?>(null, (min, pos) => min == null || pos < min ? pos : min);
      final firstExp = expenseActions
          .map((k) => RegExp(r'\b' + k + r'\b').firstMatch(low)?.start)
          .whereType<int>()
          .fold<int?>(null, (min, pos) => min == null || pos < min ? pos : min);
      if (firstInc != null && firstExp != null) {
        return firstInc < firstExp ? 'income' : 'expense';
      }
    }

    final isStandaloneTransfer = !hasIncomingNotice &&
        !hasExpenseVerb &&
        !hasIncomeKw &&
        RegExp(r'\b(?:transfer|tf|t\s+f|te\s+ef)\b').hasMatch(low);
    if (isStandaloneTransfer) return 'transfer';

    return hasIncomeKw ? 'income' : 'expense';
  }

  static (String?, String?) matchTransferWallets(String low) {
    final cleaned = low
        .replaceAll(RegExp(r'(?:rp\.?|idr)\s*[0-9.,]+', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'\b\d+(?:[.,]\d+)?\s*(?:rb|ribu|rebu|k|jt|juta|miliar|milyar|rupiah|perak)?\b', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    final m1 = RegExp(r'\bdari\s+([a-z0-9\s]+?)\s+ke\s+([a-z0-9\s]+)').firstMatch(cleaned);
    if (m1 != null) return (m1.group(1)!, m1.group(2)!);
    final m2 = RegExp(r'\bke\s+([a-z0-9\s]+?)\s+dari\s+([a-z0-9\s]+)').firstMatch(cleaned);
    if (m2 != null) return (m2.group(2)!, m2.group(1)!);
    final m3 = RegExp(r'\b(?:top\s*up|topup|isi\s*(?:saldo)?)\s+([a-z0-9\s]+?)\s+(?:dari|pakai|lewat|via)\s+([a-z0-9\s]+)').firstMatch(cleaned);
    if (m3 != null) return (m3.group(2)!, m3.group(1)!);
    final m4 = RegExp(r'\b(?:transfer|tf|t\s+f|te\s+ef|pindah(?:\s+saldo|\s+dana)?|kirim)\s+(?!ke\b|dari\b)([a-z0-9\s]+?)\s+ke\s+([a-z0-9\s]+)').firstMatch(cleaned);
    if (m4 != null) return (m4.group(1)!, m4.group(2)!);
    final mToOnly = RegExp(r'\b(?:transfer|tf|t\s+f|te\s+ef|kirim|pindah(?:\s+saldo|\s+dana)?)\s+ke\s+([a-z0-9\s]+)').firstMatch(cleaned);
    if (mToOnly != null) return (null, mToOnly.group(1)!);
    final mFromOnly = RegExp(r'\b(?:transfer|tf|t\s+f|te\s+ef|kirim|pindah(?:\s+saldo|\s+dana)?)\s+dari\s+([a-z0-9\s]+)').firstMatch(cleaned);
    if (mFromOnly != null) return (mFromOnly.group(1)!, null);
    return (null, null);
  }
}
