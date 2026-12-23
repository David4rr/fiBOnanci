import 'package:flutter/material.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/formatters/rupiah_input_formatter.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

class CurrencyAmountField extends StatelessWidget {
  final TextEditingController controller;
  final Color? prefixColor;
  final bool autofocus;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final TextStyle? style;
  final TextStyle? prefixStyle;
  final double borderRadius;
  final Color? fillColor;
  final String? labelText;
  final String? hintText;
  final TextStyle? hintStyle;
  final TextStyle? labelStyle;
  final String? errorText;

  const CurrencyAmountField({
    super.key,
    required this.controller,
    this.prefixColor,
    this.autofocus = false,
    this.focusNode,
    this.onChanged,
    this.style,
    this.prefixStyle,
    this.borderRadius = 16,
    this.fillColor,
    this.labelText,
    this.hintText,
    this.hintStyle,
    this.labelStyle,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveFill = fillColor ?? AppColors.canvasInputSearch;
    final effectivePrefixColor = prefixColor ?? (AppColors.isDark ? AppColors.neoChartreuse : AppColors.textIncome);
    final effectiveStyle = style ?? AppTypography.heroGreeting.copyWith(color: AppColors.textWhite);
    final effectivePrefixStyle = prefixStyle ?? AppTypography.heroGreeting.copyWith(color: effectivePrefixColor);

    return Semantics(
      identifier: 'currency_amount_input',
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        keyboardType: TextInputType.number,
        inputFormatters: [RupiahInputFormatter()],
        style: effectiveStyle,
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: labelText,
          labelStyle: labelStyle ?? (labelText != null ? AppTypography.listSubtitle : null),
          hintText: hintText,
          hintStyle: hintStyle ?? effectiveStyle.copyWith(color: AppColors.textMuted),
          errorText: errorText,
          prefixText: AppCurrency.symbolOf(context),
          prefixStyle: effectivePrefixStyle,
          filled: true,
          fillColor: effectiveFill,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(borderRadius),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }
}
