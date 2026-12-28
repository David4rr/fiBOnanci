import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_event.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/common/common_widgets.dart';
import 'pocket_celengan_options.dart';
import 'pocket_type_selector.dart';

/// Reusable Add/Edit Pocket form shared by modal bottom sheet and inline sub-routes.
class AddPocketSheetContent extends StatefulWidget {
  final PocketEntry? editingPocket;
  final String? initialType;
  final bool isInline;
  final VoidCallback onDone;

  const AddPocketSheetContent({
    super.key,
    this.editingPocket,
    this.initialType,
    this.isInline = false,
    required this.onDone,
  });

  @override
  State<AddPocketSheetContent> createState() => _AddPocketSheetContentState();
}

class _AddPocketSheetContentState extends State<AddPocketSheetContent> {
  late final TextEditingController _nameController;
  late final TextEditingController _targetController;
  final _initialController = TextEditingController();
  late String _selectedType;
  String? _selectedWalletId, _imagePath, _nameError, _initialError;
  late bool _autoSweepSurplus, _reminderEnabled;

  bool get _isEdit => widget.editingPocket != null;

  @override
  void initState() {
    super.initState();
    final p = widget.editingPocket;
    _nameController = TextEditingController(text: p?.name ?? '');
    _targetController = TextEditingController(
      text: p?.targetAmount != null && p!.targetAmount! > 0
          ? AppCurrency.formatInputOf(context, p.targetAmount!)
          : '',
    );
    _selectedType = p?.type ?? widget.initialType ?? 'savings';
    _selectedWalletId = p?.linkedWalletId;
    _imagePath = p?.imagePath;
    _autoSweepSurplus = p?.autoSweepSurplus ?? false;
    _reminderEnabled = p?.reminderEnabled ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _targetController.dispose();
    _initialController.dispose();
    super.dispose();
  }

  void _save(List<WalletEntry> activeWallets, String? effectiveWalletId, Map<String, dynamic> currentType) {
    final l10n = AppL10n.of(context), fmt = AppCurrency.read(context);
    final name = _nameController.text.trim();
    if (name.isEmpty) { setState(() => _nameError = l10n.pocketNameRequired); return; }
    final target = AppCurrency.parseInputOf(context, _targetController.text);
    final initial = AppCurrency.parseInputOf(context, _initialController.text);
    if (!_isEdit && initial > 0 && (effectiveWalletId == null || activeWallets.isEmpty)) {
      setState(() => _initialError = l10n.pocketNoActiveAccounts); return;
    }
    if (!_isEdit && initial > 0 && effectiveWalletId != null) {
      final wallet = activeWallets.where((w) => w.id == effectiveWalletId).firstOrNull;
      if (wallet == null || initial > wallet.balance) {
        setState(() => _initialError = wallet == null ? l10n.pocketErrInvalidWallet : l10n.pocketInsufficientBalance(fmt.format(wallet.balance)));
        return;
      }
    }
    final colorHex = currentType['color'] as String;
    final effectiveImagePath = _selectedType == 'goal' ? _imagePath : null;
    if (_isEdit) {
      context.read<FinanceBloc>().add(UpdatePocketEvent(
        pocketId: widget.editingPocket!.id, name: name, type: _selectedType,
        targetAmount: target > 0 ? target : null, colorHex: colorHex, iconName: 'flag',
        linkedWalletId: effectiveWalletId, imagePath: effectiveImagePath,
        autoSweepSurplus: _autoSweepSurplus, reminderEnabled: _reminderEnabled,
      ));
    } else {
      context.read<FinanceBloc>().add(AddPocketEvent(
        name: name, type: _selectedType, targetAmount: target > 0 ? target : null, initialAmount: initial,
        colorHex: colorHex, iconName: 'flag', linkedWalletId: effectiveWalletId,
        imagePath: effectiveImagePath, autoSweepSurplus: _autoSweepSurplus, reminderEnabled: _reminderEnabled,
      ));
    }
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context), fmt = AppCurrency.read(context);
    final viewInset = MediaQuery.of(context).viewInsets.bottom;
    return BlocBuilder<FinanceBloc, FinanceState>(
      builder: (context, state) {
        final activeWallets = state.wallets.where((w) => !w.isDeleted && w.balance.isFinite).toList();
        final effectiveWalletId = activeWallets.any((w) => w.id == _selectedWalletId)
            ? _selectedWalletId
            : (activeWallets.isNotEmpty ? activeWallets.first.id : null);
        final currentType = kPocketTypes.firstWhere((t) => t['id'] == _selectedType, orElse: () => kPocketTypes.first);
        final activeColor = AppColors.fromHex(currentType['color'] as String);
        final form = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!widget.isInline) ...[
              const ModalGrabHandle(padding: EdgeInsets.only(bottom: 14)),
              ModalHeader(title: l10n.addPocketTitle, subtitle: l10n.addPocketSubtitle, onClose: widget.onDone),
              const SizedBox(height: 16),
            ],
            Text(l10n.addPocketTypeHeader, style: AppTypography.listSubtitle),
            const SizedBox(height: 8),
            PocketTypeSelector(selectedType: _selectedType, onSelectType: (id) => setState(() => _selectedType = id)),
            const SizedBox(height: 16),
            PocketTypeSelector.buildTextField(
              controller: _nameController, label: l10n.addPocketNameLabel, hintText: l10n.hintPocketName, errorText: _nameError,
              onChanged: (_) { if (_nameError != null) setState(() => _nameError = null); },
            ),
            const SizedBox(height: 12),
            CurrencyAmountField(controller: _targetController, labelText: l10n.addPocketTargetLabel, hintText: '0', prefixColor: AppColors.textAccent),
            const SizedBox(height: 12),
            if (!_isEdit) ...[
              CurrencyAmountField(
                controller: _initialController, labelText: l10n.addPocketInitialLabel, hintText: '0', errorText: _initialError, prefixColor: AppColors.textAccent,
                onChanged: (_) { if (_initialError != null) setState(() => _initialError = null); },
              ),
              const SizedBox(height: 12),
            ],
            if (_selectedType == 'goal') ...[
              PocketWishImagePicker(profileId: state.profile.id, imagePath: _imagePath, onImageChanged: (val) => setState(() => _imagePath = val)),
              const SizedBox(height: 12),
            ],
            PocketAutoSweepToggles(
              autoSweepSurplus: _autoSweepSurplus, reminderEnabled: _reminderEnabled,
              onAutoSweepChanged: (val) => setState(() => _autoSweepSurplus = val),
              onReminderChanged: (val) => setState(() => _reminderEnabled = val),
            ),
            if (activeWallets.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(l10n.addPocketSourceAccount, style: AppTypography.listSubtitle),
              const SizedBox(height: 6),
              AppDropdownField<String>(
                value: effectiveWalletId, hintText: l10n.addPocketSourceAccount,
                onChanged: (val) => setState(() => _selectedWalletId = val),
                options: activeWallets.map((w) => AppDropdownOption<String>(
                  value: w.id, label: '${w.name} (${fmt.format(w.balance)})', accentColor: AppColors.textAccent,
                  leading: Icon(Icons.account_balance_wallet_outlined, size: 18, color: AppColors.textAccent),
                )).toList(),
              ),
            ],
            const SizedBox(height: 24),
            Row(children: [
              Expanded(
                flex: 1,
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(side: BorderSide(color: AppColors.canvasBorder), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                    onPressed: widget.onDone,
                    child: Text(l10n.catCancelBtn, style: AppTypography.listTitle.copyWith(color: AppColors.textMuted, fontWeight: FontWeight.w600)),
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
                    onPressed: () => _save(activeWallets, effectiveWalletId, currentType),
                    child: Text(_isEdit ? l10n.pocketSaveChangesBtn : l10n.pocketCreateNow, style: GoogleFonts.plusJakartaSans(color: AppColors.canvasBg, fontWeight: FontWeight.w800, fontSize: 15)),
                  ),
                ),
              ),
            ]),
          ],
        );
        return widget.isInline ? form : Padding(padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + viewInset), child: SingleChildScrollView(child: form));
      },
    );
  }
}
