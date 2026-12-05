import 'smart_input_rules.dart';
import 'smart_transaction_draft.dart';

/// Separates explicit or contextual transaction notes from type, amount, and wallet phrases.
class SmartNoteExtractor {
  static final RegExp _explicitMarkerRx = RegExp(
    r'\b(?:catatan(?:nya)?|notes?|keterangan|ket|deskripsi)\s*[:\-]?\s+(.+)$',
    caseSensitive: false,
  );

  static const Set<String> _fillerWords = {
    'saya', 'aku', 'mendapat', 'mendapatkan', 'dapat', 'dapet', 'terima',
    'menerima', 'uang', 'dana', 'saldo', 'masuk', 'keluar', 'pengeluaran',
    'pemasukan', 'pendapatan', 'penghasilan', 'transaksi', 'transfer',
    'pindah', 'top', 'up', 'topup', 'isi', 'catat', 'catatkan', 'masukkan',
    'input', 'rekam', 'ada', 'di', 'ke', 'dari', 'pada', 'rekening',
    'dompet', 'bank', 'pakai', 'via', 'menggunakan', 'lewat', 'dengan',
    'untuk', 'buat', 'keperluan', 'tolong', 'ini', 'itu', 'ya',
  };

  static String? extractCleanNotes({
    required String text,
    required SmartInputSource source,
    String? matchedWalletName,
    String? matchedDestinationWalletName,
    List<String> matchedWalletTokens = const [],
  }) {
    if (source == SmartInputSource.voice) {
      return _extractVoiceNotes(
        text: text,
        matchedWalletName: matchedWalletName,
        matchedDestinationWalletName: matchedDestinationWalletName,
        matchedWalletTokens: matchedWalletTokens,
      );
    }
    return _extractOcrNotes(text);
  }

  /// Splits raw voice transcript into `[parsingText, explicitNote]` if a marker exists.
  static (String, String?) splitExplicitNote(String text) {
    final match = _explicitMarkerRx.firstMatch(text);
    if (match == null) return (text, null);
    final before = text.substring(0, match.start).trim();
    final explicit = match.group(1)!.trim();
    if (explicit.isEmpty) return (text, null);
    return (before.isEmpty ? text : before, explicit);
  }

  static String? _extractVoiceNotes({
    required String text,
    String? matchedWalletName,
    String? matchedDestinationWalletName,
    List<String> matchedWalletTokens = const [],
  }) {
    final (_, explicitNote) = splitExplicitNote(text);
    if (explicitNote != null) {
      final cleanedExplicit = explicitNote.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (cleanedExplicit.isEmpty) return null;
      return cleanedExplicit[0].toUpperCase() + cleanedExplicit.substring(1);
    }

    var note = text
        .replaceAll(RegExp(r'(?:Rp\.?|IDR)\s*[0-9.,]+', caseSensitive: false), '')
        .replaceAll(
          RegExp(
            r'\b\d+(?:[.,]\d+)?\s*(?:rb|ribu|rebu|k|jt|juta|miliar|milyar|rupiah|perak)?\b',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(
          RegExp(
            r'\b(?:satu|dua|tiga|empat|lima|enam|tujuh|delapan|sembilan|sepuluh|sebelas|belas|puluh|seratus|ratus|seribu|ribu|sejuta|juta|miliar|milyar|setengah|rupiah|perak|seceng|goceng|ceban|goban|cepek)\b',
            caseSensitive: false,
          ),
          '',
        );

    final walletTerms = <String>{
      ...SmartInputRules.walletAliases.values.expand((v) => v),
      if (matchedWalletName != null && matchedWalletName.trim().isNotEmpty)
        matchedWalletName.trim().toLowerCase(),
      if (matchedDestinationWalletName != null &&
          matchedDestinationWalletName.trim().isNotEmpty)
        matchedDestinationWalletName.trim().toLowerCase(),
      ...matchedWalletTokens.map((t) => t.trim().toLowerCase()).where((t) => t.isNotEmpty),
    }.toList()
      ..sort((a, b) => b.length.compareTo(a.length));

    final escapedAliases = walletTerms.map(RegExp.escape).join('|');
    if (escapedAliases.isNotEmpty) {
      note = note
          .replaceAll(
            RegExp(
              r'\b(?:pakai|via|dari|ke|di|pada|masuk\s+(?:ke|di)|menggunakan|lewat|dengan)\s+(?:rekening(?:\s+[a-zA-Z0-9]+)?|dompet(?:\s+[a-zA-Z0-9]+)?|bank(?:\s+[a-zA-Z0-9]+)?|' +
                  escapedAliases +
                  r')\b',
              caseSensitive: false,
            ),
            '',
          )
          .replaceAll(
            RegExp(
              r'\b(?:rekening|dompet|bank)\s+(?:' + escapedAliases + r')\b',
              caseSensitive: false,
            ),
            '',
          )
          .replaceAll(RegExp(r'\b(?:' + escapedAliases + r')\b', caseSensitive: false), '');
    }

    note = note
        .replaceAll(RegExp(r'\b(?:sebesar|senilai)\b', caseSensitive: false), '')
        .replaceAll(
          RegExp(
            r'^\s*(?:tolong\s+)?(?:catat|catatkan|masukkan|input|rekam)\s+',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(
          RegExp(
            r'\b(?:pengeluaran|pemasukan|pendapatan|penghasilan|uang\s+keluar|uang\s+masuk|dana\s+keluar|dana\s+masuk|pindah\s+saldo|pindah\s+dana|transfer|top\s*up|topup|isi\s+saldo)\b',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceFirst(RegExp(r'^(?:untuk|buat|keperluan)\s+', caseSensitive: false), '')
        .trim();

    final words = RegExp(r'[a-zA-Z0-9]+')
        .allMatches(note)
        .map((m) => m.group(0)!.toLowerCase())
        .toList();
    final isPureFiller = words.isEmpty || words.every(_fillerWords.contains);
    if (isPureFiller) return null;

    return note[0].toUpperCase() + note.substring(1);
  }

  static String? _extractOcrNotes(String text) {
    final lines = text
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.length >= 3)
        .toList();
    for (final l in lines) {
      final m = RegExp(
        r'^(?:merchant|penerima|tujuan|toko|outlet)\s*[:\-]\s*(.+)$',
        caseSensitive: false,
      ).firstMatch(l);
      if (m != null && m.group(1)!.trim().isNotEmpty) return m.group(1)!.trim();
    }
    final skipHeader = RegExp(
      r'^(struk|bukti|transaksi|berhasil|sukses|tanggal|waktu|no\.|npwp|jl\.|jalan|telp|welcome|terima\s*kasih|kasir|copy|receipt|\d+)',
      caseSensitive: false,
    );
    for (final l in lines) {
      if (!skipHeader.hasMatch(l) &&
          !l.contains('Rp') &&
          !RegExp(r'\d{3}[.,]\d{3}').hasMatch(l)) {
        return l.length > 42 ? l.substring(0, 42).trim() : l;
      }
    }
    return lines.isNotEmpty
        ? (lines.first.length > 42 ? lines.first.substring(0, 42) : lines.first)
        : null;
  }
}
