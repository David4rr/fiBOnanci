import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../bloc/finance/finance_bloc.dart';
import '../../bloc/finance/finance_event.dart';
import '../../core/formatters/app_currency.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/split_bill_service.dart';
import '../../core/l10n/locale_notifier.dart';
import '../theme/app_colors.dart';
import 'common/common_widgets.dart';
import 'transaction_modal_form.dart';
import 'transaction_modal_selectors.dart';
import 'transaction_split_section.dart';

export 'transaction_modal_selectors.dart';

class TransactionModal extends StatefulWidget {
  final String? initialWalletId;
  final SmartInputSource? initialInputSource;
  final SmartTransactionDraft? initialDraft;
  final VoidCallback? onClose, onSaved;
  final bool isInline;

  const TransactionModal({super.key, this.initialWalletId, this.initialInputSource, this.initialDraft, this.onClose, this.onSaved, this.isInline = false});

  static Future<void> show(BuildContext context, {String? initialWalletId, SmartInputSource? initialInputSource, SmartTransactionDraft? initialDraft}) =>
      showModalBottomSheet<void>(
        context: context, isScrollControlled: true, backgroundColor: AppColors.canvasCardSurface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        clipBehavior: Clip.antiAlias,
        builder: (ctx) => TransactionModal(initialWalletId: initialWalletId, initialInputSource: initialInputSource, initialDraft: initialDraft),
      );
  @override
  State<TransactionModal> createState() => _TransactionModalState();
}

class _TransactionModalState extends State<TransactionModal> {
  final _amountController = TextEditingController();
  final _notesController = TextEditingController();
  String _type = 'expense';
  String? _selectedWalletId, _selectedDestinationWalletId, _selectedCategoryId, _selectedTargetProfileId;
  bool _requireExplicitWallet = false, _requireExplicitCategory = false, _splitEnabled = false, _splitEqual = true, _splitIncludeSelf = true;
  double? _splitActualDebitOverride;
  List<WalletEntry> _targetProfileWallets = const [];
  List<SplitShareDraft> _debtors = const [];

  @override
  void initState() {
    super.initState();
    final state = context.read<FinanceBloc>().state;
    _selectedTargetProfileId = state.profile.id;
    if (state.wallets.isNotEmpty) {
      _selectedWalletId = (widget.initialWalletId != null && state.wallets.any((w) => w.id == widget.initialWalletId))
          ? widget.initialWalletId : state.wallets.first.id;
      final others = state.wallets.where((w) => w.id != _selectedWalletId).toList();
      _selectedDestinationWalletId = others.isNotEmpty ? others.first.id : (state.wallets.length > 1 ? state.wallets[1].id : null);
    }
    final initialCats = state.categories.where((c) => c.type == _type).toList();
    if (initialCats.isNotEmpty) _selectedCategoryId = initialCats.first.id;
    if (widget.initialDraft != null) _applyDraft(widget.initialDraft!);
    if (widget.initialInputSource != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _triggerSmartInput(widget.initialInputSource!); });
    }
  }

  @override
  void dispose() { _amountController.dispose(); _notesController.dispose(); super.dispose(); }

  void _applyDraft(SmartTransactionDraft draft) {
    _type = draft.type;
    if (draft.amount != null && draft.amount! > 0) _amountController.text = NumberFormat.decimalPattern('id_ID').format(draft.amount!.round());
    if (draft.walletId != null) { _selectedWalletId = draft.walletId; _requireExplicitWallet = false; }
    else if (widget.initialWalletId == null) { _selectedWalletId = null; _requireExplicitWallet = true; }
    _selectedDestinationWalletId = draft.destinationWalletId ?? _selectedDestinationWalletId;
    if (draft.type != 'transfer' && draft.categoryId == null) { _selectedCategoryId = null; _requireExplicitCategory = true; }
    else if (draft.categoryId != null) { _selectedCategoryId = draft.categoryId; _requireExplicitCategory = false; }
    if (draft.notes != null && draft.notes!.isNotEmpty) _notesController.text = draft.notes!;
  }

  Future<void> _triggerSmartInput(SmartInputSource source) async {
    final state = context.read<FinanceBloc>().state;
    final draft = await executeSmartTransactionCapture(
      context, source: source, wallets: state.wallets, categories: state.categories, preferredWalletId: _selectedWalletId, recentTransactions: state.transactions,
    );
    if (!mounted || draft == null || !draft.hasMeaningfulData) return;
    setState(() => _applyDraft(draft));
    HapticFeedback.mediumImpact();
  }

  Future<void> _handleTargetProfileChanged(String profileId, ProfileEntry currentProfile) async {
    setState(() => _selectedTargetProfileId = profileId);
    if (profileId != currentProfile.id) {
      final wallets = await context.read<FinanceBloc>().repository.getWallets(profileId: profileId);
      if (mounted && _selectedTargetProfileId == profileId) {
        setState(() { _targetProfileWallets = wallets; _selectedDestinationWalletId = wallets.firstOrNull?.id; });
      }
    } else {
      final others = context.read<FinanceBloc>().state.wallets.where((w) => w.id != _selectedWalletId).toList();
      setState(() => _selectedDestinationWalletId = others.firstOrNull?.id);
    }
  }

  void _onSave() {
    final l10n = AppL10n.of(context);
    final amount = AppCurrency.parseInputOf(context, _amountController.text);
    if (_selectedWalletId == null) { AppSnackBar.showWarning(context, l10n.txSelectAccount); return; }
    if (_type != 'transfer' && _selectedCategoryId == null) { AppSnackBar.showWarning(context, l10n.txSelectCategory); return; }
    if (amount <= 0) return;
    final bloc = context.read<FinanceBloc>();
    final isCross = _type == 'transfer' && _selectedTargetProfileId != null && _selectedTargetProfileId != bloc.state.profile.id;
    if (isCross && _selectedDestinationWalletId == null) { AppSnackBar.showWarning(context, l10n.txErrDestEmptyTitle, message: l10n.txErrDestEmptyMsg); return; }
    if (!isCross && _type == 'transfer' && (_selectedDestinationWalletId == null || _selectedDestinationWalletId == _selectedWalletId)) {
      AppSnackBar.showWarning(context, l10n.txErrSameAccountTitle, message: l10n.txErrSameAccountMsg);
      return;
    }
    final note = _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null;
    if (_type == 'expense' && _splitEnabled) {
      final isEn = l10n.localeName.startsWith('en');
      final resolved = resolveEffectiveSplitShares(totalAmount: amount, debtors: _debtors, isEqualSplit: _splitEqual, includeSelf: _splitIncludeSelf);
      final summary = SplitCheckoutCalculator.evaluate(billTotal: amount, shares: resolved, actualWalletDebitOverride: _splitActualDebitOverride);
      if (!summary.isValid) { AppSnackBar.showWarning(context, 'Split Bill', message: localizedSplitCheckoutError(summary, AppCurrency.read(context), l10n)); return; }
      final finalNote = SplitCheckoutCalculator.appendCheckoutNote(userNote: note, summary: summary, formatAmount: AppCurrency.read(context).format, isEn: isEn);
      if (summary.owedShares.isNotEmpty) {
        bloc.add(AddSplitTransactionEvent(walletId: _selectedWalletId!, categoryId: _selectedCategoryId!, amount: summary.actualWalletDebit, shares: summary.owedShares, notes: finalNote, transactionDate: DateTime.now()));
      } else {
        bloc.add(AddTransactionEvent(walletId: _selectedWalletId!, amount: summary.actualWalletDebit, type: 'expense', transactionDate: DateTime.now(), categoryId: _selectedCategoryId!, notes: finalNote));
      }
    } else if (isCross) {
      bloc.add(TransferCrossProfileEvent(sourceWalletId: _selectedWalletId!, destinationWalletId: _selectedDestinationWalletId!, amount: amount, notes: note, transactionDate: DateTime.now()));
    } else {
      bloc.add(AddTransactionEvent(
        walletId: _selectedWalletId!, amount: amount, type: _type, transactionDate: DateTime.now(),
        categoryId: _type == 'transfer' ? '11111111-1111-4111-8111-111111111111' : _selectedCategoryId!,
        destinationWalletId: _type == 'transfer' ? _selectedDestinationWalletId : null, notes: note,
      ));
    }
    if (widget.onSaved != null) { widget.onSaved!(); } else { Navigator.pop(context); }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final state = context.watch<FinanceBloc>().state;
    if (_selectedWalletId != null && !state.wallets.any((w) => w.id == _selectedWalletId)) _selectedWalletId = null;
    if (!_requireExplicitWallet && _selectedWalletId == null && state.wallets.isNotEmpty) _selectedWalletId = state.wallets.first.id;
    final isCross = _type == 'transfer' && _selectedTargetProfileId != null && _selectedTargetProfileId != state.profile.id;
    final destWallets = isCross ? _targetProfileWallets : state.wallets.where((w) => w.id != _selectedWalletId).toList();
    if (_selectedDestinationWalletId == null || !destWallets.any((w) => w.id == _selectedDestinationWalletId)) _selectedDestinationWalletId = destWallets.isNotEmpty ? destWallets.first.id : null;
    final matchingCats = state.categories.where((c) => !c.isDeleted && c.type == _type).toList();
    if (_type != 'transfer' && !_requireExplicitCategory && (_selectedCategoryId == null || !matchingCats.any((c) => c.id == _selectedCategoryId))) _selectedCategoryId = matchingCats.isNotEmpty ? matchingCats.first.id : null;
    if (_type != 'transfer' && _selectedCategoryId != null && !matchingCats.any((c) => c.id == _selectedCategoryId)) _selectedCategoryId = null;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.canvasCardSurface, borderRadius: widget.isInline ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(28))),
      child: Padding(
        padding: widget.isInline ? EdgeInsets.fromLTRB(20, 16, 20, 48 + bottomInset) : EdgeInsets.fromLTRB(24, 16, 24, 24 + bottomInset),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!widget.isInline) TransactionModalHeaderView(type: _type, onClose: widget.onClose ?? () => Navigator.pop(context)),
              TransactionFormInputs(
                type: _type, amountController: _amountController,
                onTypeChanged: (t) => setState(() { _type = t; _requireExplicitCategory = false; final cats = state.categories.where((c) => !c.isDeleted && c.type == t).toList(); _selectedCategoryId = cats.isNotEmpty ? cats.first.id : null; }),
                selectedWalletId: _selectedWalletId, wallets: state.wallets,
                onWalletChanged: (val) => setState(() { _selectedWalletId = val; _requireExplicitWallet = false; }),
                profiles: state.profiles, currentProfile: state.profile,
                selectedTargetProfileId: _selectedTargetProfileId ?? state.profile.id,
                onTargetProfileChanged: (pId) => _handleTargetProfileChanged(pId, state.profile),
                selectedDestinationWalletId: _selectedDestinationWalletId, destWallets: destWallets,
                onDestinationWalletChanged: (val) => setState(() => _selectedDestinationWalletId = val),
                selectedCategoryId: _selectedCategoryId, matchingCats: matchingCats, recentTransactions: state.transactions,
                onCategoryChanged: (val) => setState(() { _selectedCategoryId = val; _requireExplicitCategory = false; }),
                notesController: _notesController,
                splitSection: _type != 'expense' ? null : TransactionSplitSection(
                  enabled: _splitEnabled, isEqualSplit: _splitEqual, includeSelf: _splitIncludeSelf, allowDebitOverride: true,
                  walletName: state.wallets.where((w) => w.id == _selectedWalletId).firstOrNull?.name,
                  actualDebitOverride: _splitActualDebitOverride, amountController: _amountController, debtors: _debtors,
                  recentDebtors: state.receivables.where((r) => !r.isDeleted).map((r) => r.debtorName).toList(),
                  onToggleEnabled: (v) => setState(() => _splitEnabled = v), onModeChanged: (eq) => setState(() => _splitEqual = eq),
                  onIncludeSelfChanged: (inc) => setState(() => _splitIncludeSelf = inc),
                  onAddDebtor: (name) => setState(() => _debtors = [..._debtors, SplitShareDraft(debtorName: name, amount: 0)]),
                  onRemoveDebtor: (i) => setState(() => _debtors = [..._debtors]..removeAt(i)),
                  onTogglePaidDirect: (i) => setState(() { final n = [..._debtors]; n[i] = n[i].copyWith(isPaidDirect: !n[i].isPaidDirect); _debtors = n; }),
                  onActualDebitOverrideChanged: (v) => setState(() => _splitActualDebitOverride = v),
                  onCustomAmountChanged: (i, amt) => setState(() { final n = [..._debtors]; n[i] = n[i].copyWith(amount: amt); _debtors = n; }),
                ),
                onCancel: widget.onClose ?? () => Navigator.pop(context), onSave: _onSave,
              ),
            ]),
        ),
      ),
    );
  }
}
