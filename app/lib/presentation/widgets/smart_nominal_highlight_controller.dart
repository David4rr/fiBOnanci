import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class NominalHighlightController extends TextEditingController {
  static final _incomeRx = RegExp(
    r'\b(gaji|gajian|upah|honor|tunjangan|bonus|thr|terima|menerima|diterima|dapat|mendapat|mendapatkan|dapet|masuk|pemasukan|pendapatan|penghasilan|income|refund|cashback|reimburse|dividen|komisi|insentif|jualan|penjualan|untung|laba|profit|hadiah|cair|pencairan|kiriman|dikasih|ditransfer)\b',
    caseSensitive: false,
  );
  static final _nominalRx = RegExp(
    r'(?:(?:rp|idr)\.?\s*)?(?:\d+(?:[.,]\d+)*(?:\s*(?:ribu|rb|k|juta|jt|ratus|puluh))?|\b(?:satu|dua|tiga|empat|lima|enam|tujuh|delapan|sembilan|sepuluh|sebelas|belas|puluh|seratus|ratus|seribu|ribu|sejuta|juta|setengah)(?:\s+(?:satu|dua|tiga|empat|lima|enam|tujuh|delapan|sembilan|sepuluh|sebelas|belas|puluh|seratus|ratus|seribu|ribu|sejuta|juta|setengah))*\b)',
    caseSensitive: false,
  );

  static TextSpan buildHighlightedSpan(String src, TextStyle? baseStyle) {
    final nominalColor = _incomeRx.hasMatch(src) ? AppColors.neoMint : AppColors.statusDeficit;
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final m in _nominalRx.allMatches(src)) {
      if (m.start > cursor) spans.add(TextSpan(text: src.substring(cursor, m.start)));
      spans.add(TextSpan(
        text: m.group(0),
        style: baseStyle?.copyWith(color: nominalColor, fontWeight: FontWeight.w800),
      ));
      cursor = m.end;
    }
    if (cursor < src.length) spans.add(TextSpan(text: src.substring(cursor)));
    return TextSpan(style: baseStyle, children: spans);
  }

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) =>
      buildHighlightedSpan(text, style);
}
