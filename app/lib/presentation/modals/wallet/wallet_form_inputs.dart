import 'package:flutter/material.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'wallet_type_selector.dart';

class WalletFormInputs extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController balanceController;
  final TextEditingController accountNumberController;
  final String symbol;
  final String selectedType;
  final ValueChanged<String> onTypeChanged;
  final String? nameError;

  const WalletFormInputs({
    super.key,
    required this.nameController,
    required this.balanceController,
    required this.accountNumberController,
    required this.symbol,
    required this.selectedType,
    required this.onTypeChanged,
    this.nameError,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(
          controller: nameController,
          hintText: l10n.hintWalletName,
          errorText: nameError,
        ),
        const SizedBox(height: 12),
        CurrencyAmountField(
          controller: balanceController,
          labelText: l10n.hintInitialBalance(symbol.trim()),
          hintText: '0',
          prefixColor: AppColors.neoChartreuse,
        ),
        const SizedBox(height: 12),
        AppTextField(
          controller: accountNumberController,
          hintText: l10n.hintAccountNumber,
        ),
        const SizedBox(height: 12),
        WalletTypeSelector(
          selectedType: selectedType,
          onTypeChanged: onTypeChanged,
        ),
      ],
    );
  }
}
