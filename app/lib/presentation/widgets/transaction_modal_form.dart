import 'package:flutter/material.dart';
import '../../data/database/app_database.dart';
import '../../core/l10n/locale_notifier.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'common/common_widgets.dart';
import 'transaction_cross_profile_selector.dart';
import 'transaction_modal_selectors.dart';

class TransactionModalHeaderView extends StatelessWidget {
  final String type;
  final VoidCallback onClose;

  const TransactionModalHeaderView({super.key, required this.type, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ModalGrabHandle(padding: EdgeInsets.only(bottom: 14)),
        ModalHeader(
          title: l10n.txModalTitle,
          subtitle: type == 'expense'
              ? l10n.txModalSubExpense
              : (type == 'income' ? l10n.txModalSubIncome : l10n.txModalSubTransfer),
          titleStyle: AppTypography.modalTitle,
          subtitleStyle: AppTypography.modalSubtitle,
          onClose: onClose,
        ),
      ],
    );
  }
}

class TransactionFormInputs extends StatelessWidget {
  final String type;
  final ValueChanged<String> onTypeChanged;
  final TextEditingController amountController;
  final String? selectedWalletId;
  final List<WalletEntry> wallets;
  final ValueChanged<String?> onWalletChanged;
  final List<ProfileEntry> profiles;
  final ProfileEntry currentProfile;
  final String selectedTargetProfileId;
  final ValueChanged<String> onTargetProfileChanged;
  final String? selectedDestinationWalletId;
  final List<WalletEntry> destWallets;
  final ValueChanged<String?> onDestinationWalletChanged;
  final String? selectedCategoryId;
  final List<CategoryEntry> matchingCats;
  final ValueChanged<String?> onCategoryChanged;
  final List<TransactionEntry> recentTransactions;
  final TextEditingController notesController;
  final Widget? splitSection;
  final VoidCallback onCancel, onSave;

  const TransactionFormInputs({
    super.key,
    required this.type,
    required this.onTypeChanged,
    required this.amountController,
    required this.selectedWalletId,
    required this.wallets,
    required this.onWalletChanged,
    required this.profiles,
    required this.currentProfile,
    required this.selectedTargetProfileId,
    required this.onTargetProfileChanged,
    required this.selectedDestinationWalletId,
    required this.destWallets,
    required this.onDestinationWalletChanged,
    required this.selectedCategoryId,
    required this.matchingCats,
    required this.onCategoryChanged,
    this.recentTransactions = const [],
    required this.notesController,
    this.splitSection,
    required this.onCancel,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final orderedWallets = sortWalletsByRecency(wallets, recentTransactions, selectedWalletId: selectedWalletId, pinSelectedFirst: true);
    final orderedCats = sortCategoriesByUsage(matchingCats, recentTransactions);
    final sourceName = wallets.where((w) => w.id == selectedWalletId).firstOrNull?.name;
    final walletLabel = selectedWalletId == null
        ? (type == 'transfer' ? l10n.txSelectSourceAccount : l10n.txSelectAccount)
        : (type == 'transfer' ? l10n.txQuickTransferFrom : l10n.txQuickEditAccount);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TransactionTypeToggle(selectedType: type, onTypeChanged: onTypeChanged),
        const SizedBox(height: 16),
        CurrencyAmountField(controller: amountController),
        const SizedBox(height: 16),
        QuickWalletRow(
          label: walletLabel,
          trailingHint: orderedWallets.length > 3 ? l10n.txQuickSwipeHint : null,
          wallets: orderedWallets,
          selectedWalletId: selectedWalletId,
          activeBackgroundColor: type == 'transfer' ? AppColors.neoCyan : null,
          onSelected: onWalletChanged,
        ),
        const SizedBox(height: 16),
        if (type == 'transfer')
          TransactionTransferDestinationSelector(
            profiles: profiles, currentProfile: currentProfile,
            selectedTargetProfileId: selectedTargetProfileId,
            onTargetProfileChanged: onTargetProfileChanged,
            selectedDestinationWalletId: selectedDestinationWalletId,
            destinationWallets: destWallets,
            onDestinationWalletChanged: onDestinationWalletChanged,
            sourceWalletName: sourceName,
          )
        else
          QuickCategoryOrbs(
            categories: orderedCats,
            selectedCategoryId: selectedCategoryId,
            onSelected: onCategoryChanged,
          ),
        const SizedBox(height: 16),
        AppTextField(
          controller: notesController,
          hintText: l10n.hintNotesOptional,
          suffixIcon: NoteVoiceMicButton(controller: notesController),
        ),
        if (splitSection != null) ...[
          const SizedBox(height: 10),
          splitSection!,
        ],
        const SizedBox(height: 22),
        TransactionActionFooter(onCancel: onCancel, onSave: onSave),
      ],
    );
  }
}
