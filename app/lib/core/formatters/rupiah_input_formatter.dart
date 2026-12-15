import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Dynamic real-time thousands separator formatter for IDR amounts.
/// Automatically formats user input (e.g. "100000" -> "100.000", "1500000" -> "1.500.000").
class RupiahInputFormatter extends TextInputFormatter {
  static final NumberFormat _formatter = NumberFormat.decimalPattern('id_ID');
  static final RegExp _nonDigitRx = RegExp(r'[^\d]');

  /// Caps input at 15 digits (999.999.999.999.999) so double arithmetic stays exact.
  static const int maxDigits = 15;
  static const double maxAmount = 999999999999999;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    }

    final cleanDigits = newValue.text.replaceAll(_nonDigitRx, '');
    if (cleanDigits.isEmpty) {
      return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    }
    if (cleanDigits.length > maxDigits) {
      return oldValue;
    }

    final number = int.tryParse(cleanDigits);
    if (number == null) {
      return oldValue;
    }

    final formatted = _formatter.format(number);
    final rawOffset = newValue.selection.isValid
        ? newValue.selection.extentOffset.clamp(0, newValue.text.length)
        : newValue.text.length;
    final rawDigitsBefore = newValue.text.substring(0, rawOffset).replaceAll(_nonDigitRx, '').length;
    final normalizedDigits = number.toString();
    final strippedLeading = cleanDigits.length - normalizedDigits.length;
    final targetDigits = (rawDigitsBefore - strippedLeading).clamp(0, normalizedDigits.length);

    var cursorOffset = 0;
    var seenDigits = 0;
    while (cursorOffset < formatted.length && seenDigits < targetDigits) {
      final code = formatted.codeUnitAt(cursorOffset);
      if (code >= 0x30 && code <= 0x39) seenDigits++;
      cursorOffset++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursorOffset),
    );
  }

  /// Extracts numeric double from formatted text (e.g. "100.000" -> 100000.0)
  static double parse(String formattedText) {
    final clean = formattedText.replaceAll(_nonDigitRx, '');
    if (clean.isEmpty) return 0.0;
    final value = double.tryParse(clean);
    if (value == null || !value.isFinite) return 0.0;
    return value > maxAmount ? maxAmount : value;
  }

  /// Formats raw numeric value into thousands separated string (e.g. 100000 -> "100.000")
  static String format(num value) {
    if (!value.isFinite) return '0';
    final clamped = value.clamp(-maxAmount, maxAmount);
    return _formatter.format(clamped.toInt());
  }
}
