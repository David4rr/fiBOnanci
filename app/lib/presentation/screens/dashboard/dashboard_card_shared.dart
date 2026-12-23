import 'package:intl/intl.dart';

import '../../../core/formatters/app_currency.dart';

String compactCardAmount(double amount, NumberFormat fmt) {
  final raw = amount.isFinite ? amount : 0.0;
  final converted = fmt is ConvertedCurrencyFormat ? AppCurrency.fromBaseIdr(raw, fmt.code) : raw;
  final abs = converted.isFinite ? converted.abs() : 0.0;
  final sign = converted < 0 ? '-' : '';
  final sep = fmt is ConvertedCurrencyFormat ? ',' : fmt.symbols.DECIMAL_SEP;
  String unit(double divisor, String suffix, {bool trimOneDecimal = true}) {
    final v = abs / divisor;
    if (v >= 10 || !trimOneDecimal) return '$sign${fmt.currencySymbol}${v.toStringAsFixed(0)}$suffix';
    final s = v.toStringAsFixed(1);
    final trimmed = s.endsWith('.0') ? s.substring(0, s.length - 2) : s.replaceAll('.', sep);
    return '$sign${fmt.currencySymbol}$trimmed$suffix';
  }
  if (abs >= 1e9) return unit(1e9, 'M');
  if (abs >= 1e6) return unit(1e6, 'jt');
  if (abs >= 1e3) return unit(1e3, 'rb', trimOneDecimal: false);
  return '$sign${fmt.format(raw.abs())}';
}
