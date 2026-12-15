import 'package:fibonanci_app/core/formatters/rupiah_input_formatter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RupiahInputFormatter Unit Tests', () {
    final formatter = RupiahInputFormatter();

    test('Formats digits into Indonesian thousands separator with dots', () {
      const oldVal = TextEditingValue(text: '10');
      const newVal = TextEditingValue(text: '100000');

      final result = formatter.formatEditUpdate(oldVal, newVal);
      expect(result.text, '100.000');
      expect(result.selection.baseOffset, 7);
    });

    test('Formats millions with multiple dots', () {
      const oldVal = TextEditingValue.empty;
      const newVal = TextEditingValue(text: '15000000');

      final result = formatter.formatEditUpdate(oldVal, newVal);
      expect(result.text, '15.000.000');
    });

    test('Handles backspace and empty inputs gracefully', () {
      const oldVal = TextEditingValue(text: '100.000');
      const newVal = TextEditingValue(text: '');

      final result = formatter.formatEditUpdate(oldVal, newVal);
      expect(result.text, '');
    });

    test('parse static helper extracts clean numeric double', () {
      expect(RupiahInputFormatter.parse('100.000'), 100000.0);
      expect(RupiahInputFormatter.parse('1.500.000'), 1500000.0);
      expect(RupiahInputFormatter.parse(''), 0.0);
    });

    test('format static helper formats integer with dots', () {
      expect(RupiahInputFormatter.format(50000), '50.000');
      expect(RupiahInputFormatter.format(1250000), '1.250.000');
      expect(RupiahInputFormatter.format(-50000), '-50.000');
    });

    test('preserves cursor offset when editing in middle of digits', () {
      const oldVal = TextEditingValue(text: '100.000', selection: TextSelection.collapsed(offset: 2));
      const newVal = TextEditingValue(text: '1050.000', selection: TextSelection.collapsed(offset: 3));

      final result = formatter.formatEditUpdate(oldVal, newVal);
      expect(result.text, '1.050.000');
      expect(result.selection.extentOffset, 4);
    });

    test('handles leading zeros, non-digits, and deletion at start', () {
      final delStart = formatter.formatEditUpdate(
        const TextEditingValue(text: '1.500'),
        const TextEditingValue(text: '.500', selection: TextSelection.collapsed(offset: 0)),
      );
      expect(delStart.text, '500');
      expect(delStart.selection.extentOffset, 0);

      final leadZero = formatter.formatEditUpdate(
        const TextEditingValue(text: '500'),
        const TextEditingValue(text: '00500', selection: TextSelection.collapsed(offset: 2)),
      );
      expect(leadZero.text, '500');
      expect(leadZero.selection.extentOffset, 0);

      final allZeros = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '00', selection: TextSelection.collapsed(offset: 2)),
      );
      expect(allZeros.text, '0');
      expect(allZeros.selection.extentOffset, 1);

      final noisy = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '12abc34', selection: TextSelection.collapsed(offset: 5)),
      );
      expect(noisy.text, '1.234');
      expect(noisy.selection.extentOffset, 3);
    });

    test('enforces maxDigits and guards non-finite or overflow values', () {
      const oldVal = TextEditingValue(
        text: '999.999.999.999.999',
        selection: TextSelection.collapsed(offset: 19),
      );
      final overflow = formatter.formatEditUpdate(
        oldVal,
        const TextEditingValue(text: '9999999999999999', selection: TextSelection.collapsed(offset: 16)),
      );
      expect(overflow, oldVal);

      expect(RupiahInputFormatter.parse('9' * 30), RupiahInputFormatter.maxAmount);
      expect(RupiahInputFormatter.parse('abc'), 0.0);
      expect(RupiahInputFormatter.format(double.nan), '0');
      expect(RupiahInputFormatter.format(double.infinity), '0');
      expect(RupiahInputFormatter.format(double.negativeInfinity), '0');
      expect(RupiahInputFormatter.format(1e30), '999.999.999.999.999');
    });
  });
}
