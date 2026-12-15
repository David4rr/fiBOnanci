import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../bloc/finance/finance_bloc.dart';
import '../../bloc/finance/finance_event.dart';
import '../../bloc/finance/finance_state.dart';
import '../../core/formatters/app_currency.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../data/database/app_database.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/common/common_widgets.dart';
import 'pocket/pocket_celengan_options.dart';
import 'pocket/pocket_type_selector.dart';

export 'pocket/pocket_type_selector.dart';

class AddPocketModal {
  static void show(BuildContext context, {PocketEntry? editingPocket}) {
    final isEdit = editingPocket != null;
    final nameController = TextEditingController(text: editingPocket?.name ?? '');
    final targetController = TextEditingController(
      text: editingPocket?.targetAmount != null && editingPocket!.targetAmount! > 0
          ? AppCurrency.formatInputOf(context, editingPocket.targetAmount!)
          : '',
    );
    final initialController = TextEditingController();
    final currencyFormatter = AppCurrency.read(context);
    String selectedType = editingPocket?.type ?? 'savings';
    String? selectedWalletId = editingPocket?.linkedWalletId;
    String? imagePath = editingPocket?.imagePath;
    bool autoSweepSurplus = editingPocket?.autoSweepSurplus ?? false;
    bool reminderEnabled = editingPocket?.reminderEnabled ?? true;
    String? nameError;
    String? initialError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvasCardSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) {
        return BlocBuilder<FinanceBloc, FinanceState>(
          builder: (context, state) {
            final activeWallets = state.wallets.where((w) => !w.isDeleted && w.balance.isFinite).toList();
            final effectiveWalletId = activeWallets.any((w) => w.id == selectedWalletId) ? selectedWalletId : (activeWallets.isNotEmpty ? activeWallets.first.id : null);

            return StatefulBuilder(
              builder: (modalContext, setModalState) {
                final currentType = kPocketTypes.firstWhere((t) => t['id'] == selectedType, orElse: () => kPocketTypes.first);
                final Color activeColor = AppColors.fromHex(currentType['color'] as String);

                return Padding(
                  padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + MediaQuery.of(ctx).viewInsets.bottom),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ModalGrabHandle(padding: EdgeInsets.only(bottom: 14)),
                        ModalHeader(
                          title: AppL10n.of(context).addPocketTitle,
                          subtitle: AppL10n.of(context).addPocketSubtitle,
                          onClose: () => Navigator.pop(modalContext),
                        ),
                        const SizedBox(height: 16),
                        Text(AppL10n.of(context).addPocketTypeHeader, style: AppTypography.listSubtitle),
                        const SizedBox(height: 8),
                        PocketTypeSelector(selectedType: selectedType, onSelectType: (id) => setModalState(() => selectedType = id)),
                        const SizedBox(height: 16),
                        PocketTypeSelector.buildTextField(
                          controller: nameController, label: AppL10n.of(context).addPocketNameLabel,
                          hintText: AppL10n.of(context).hintPocketName, errorText: nameError,
                          onChanged: (_) { if (nameError != null) setModalState(() => nameError = null); },
                        ),
                        const SizedBox(height: 12),
                        CurrencyAmountField(
                          controller: targetController, labelText: AppL10n.of(context).addPocketTargetLabel,
                          hintText: '0', prefixColor: AppColors.textAccent,
                        ),
                        const SizedBox(height: 12),
                        if (!isEdit) ...[
                          CurrencyAmountField(
                            controller: initialController, labelText: AppL10n.of(context).addPocketInitialLabel,
                            hintText: '0', errorText: initialError, prefixColor: AppColors.textAccent,
                            onChanged: (_) { if (initialError != null) setModalState(() => initialError = null); },
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (selectedType == 'goal') ...[
                          PocketWishImagePicker(profileId: state.profile.id, imagePath: imagePath, onImageChanged: (val) => setModalState(() => imagePath = val)),
                          const SizedBox(height: 12),
                        ],
                        PocketAutoSweepToggles(
                          autoSweepSurplus: autoSweepSurplus, reminderEnabled: reminderEnabled,
                          onAutoSweepChanged: (val) => setModalState(() => autoSweepSurplus = val),
                          onReminderChanged: (val) => setModalState(() => reminderEnabled = val),
                        ),
                        if (activeWallets.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(AppL10n.of(context).addPocketSourceAccount, style: AppTypography.listSubtitle),
                          const SizedBox(height: 6),
                          AppDropdownField<String>(
                            value: effectiveWalletId,
                            hintText: AppL10n.of(context).addPocketSourceAccount,
                            onChanged: (val) => setModalState(() => selectedWalletId = val),
                            options: activeWallets
                                .map((w) => AppDropdownOption<String>(
                                      value: w.id,
                                      label: '${w.name} (${currencyFormatter.format(w.balance)})',
                                      accentColor: AppColors.textAccent,
                                      leading: Icon(Icons.account_balance_wallet_outlined, size: 18, color: AppColors.textAccent),
                                    ))
                                .toList(),
                          ),
                        ],
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              flex: 1,
                              child: SizedBox(
                                height: 52,
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(side: BorderSide(color: AppColors.canvasBorder), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                                  onPressed: () => Navigator.pop(ctx),
                                  child: Text(AppL10n.of(ctx).catCancelBtn, style: AppTypography.listTitle.copyWith(color: AppColors.textMuted, fontWeight: FontWeight.w600)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: SizedBox(
                                height: 52,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(backgroundColor: activeColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0),
                                  onPressed: () {
                                    final name = nameController.text.trim();
                                    if (name.isEmpty) {
                                      setModalState(() => nameError = AppL10n.of(ctx).pocketNameRequired);
                                      return;
                                    }
                                    final target = AppCurrency.parseInputOf(context, targetController.text);
                                    final initial = AppCurrency.parseInputOf(context, initialController.text);
                                    if (!isEdit && initial > 0 && (effectiveWalletId == null || activeWallets.isEmpty)) {
                                      setModalState(() => initialError = AppL10n.of(ctx).pocketNoActiveAccounts);
                                      return;
                                    }
                                    if (!isEdit && initial > 0 && effectiveWalletId != null) {
                                      final wallet = activeWallets.where((w) => w.id == effectiveWalletId).firstOrNull;
                                      if (wallet == null || initial > wallet.balance) {
                                        setModalState(() => initialError = wallet == null ? AppL10n.of(ctx).pocketErrInvalidWallet : AppL10n.of(ctx).pocketInsufficientBalance(currencyFormatter.format(wallet.balance)));
                                        return;
                                      }
                                    }
                                    final effectiveImagePath = selectedType == 'goal' ? imagePath : null;
                                    if (isEdit) {
                                      context.read<FinanceBloc>().add(UpdatePocketEvent(
                                        pocketId: editingPocket.id, name: name, type: selectedType,
                                        targetAmount: target > 0 ? target : null, colorHex: currentType['color'] as String, iconName: 'flag',
                                        linkedWalletId: effectiveWalletId, imagePath: effectiveImagePath,
                                        autoSweepSurplus: autoSweepSurplus, reminderEnabled: reminderEnabled,
                                      ));
                                    } else {
                                      context.read<FinanceBloc>().add(AddPocketEvent(
                                        name: name, type: selectedType, targetAmount: target > 0 ? target : null, initialAmount: initial,
                                        colorHex: currentType['color'] as String, iconName: 'flag',
                                        linkedWalletId: effectiveWalletId, imagePath: effectiveImagePath,
                                        autoSweepSurplus: autoSweepSurplus, reminderEnabled: reminderEnabled,
                                      ));
                                    }
                                    Navigator.pop(ctx);
                                  },
                                  child: Text(isEdit ? AppL10n.of(ctx).pocketSaveChangesBtn : AppL10n.of(ctx).pocketCreateNow, style: GoogleFonts.plusJakartaSans(color: AppColors.canvasBg, fontWeight: FontWeight.w800, fontSize: 15)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    ).whenComplete(() {
      Future<void>.delayed(const Duration(milliseconds: 400), () {
        nameController.dispose();
        targetController.dispose();
        initialController.dispose();
      });
    });
  }
}
