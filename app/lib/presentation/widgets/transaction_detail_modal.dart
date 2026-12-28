import 'dart:developer' as dev;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../bloc/finance/finance_bloc.dart';
import '../../bloc/finance/finance_event.dart';
import '../../core/formatters/app_currency.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/split_bill_service.dart';
import '../theme/app_colors.dart';
import 'common/common_widgets.dart';
import 'transaction_cross_profile_selector.dart';
import 'transaction_detail_components.dart';
import 'transaction_modal_selectors.dart';
import 'transaction_split_rows.dart';
import 'transaction_split_section.dart';

export 'transaction_detail_components.dart';

class TransactionDetailModal extends StatefulWidget {
  final TransactionEntry transaction;
  final VoidCallback? onClose, onSaved, onDeleted;
  final bool isInline;

  const TransactionDetailModal({super.key, required this.transaction, this.onClose, this.onSaved, this.onDeleted, this.isInline = false});

  static Future<void> show(BuildContext context, {required TransactionEntry transaction}) => showModalBottomSheet(
        context: context, isScrollControlled: true, useSafeArea: true, backgroundColor: AppColors.canvasCardSurface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        clipBehavior: Clip.antiAlias, builder: (_) => TransactionDetailModal(transaction: transaction),
      );

  @override
  State<TransactionDetailModal> createState() => _TransactionDetailModalState();
}

class _TransactionDetailModalState extends State<TransactionDetailModal> {
  late final TextEditingController _amountController, _notesController;
  late String _type, _walletId, _categoryId;
  String? _destinationWalletId;
  bool _splitEnabled = false, _splitEqual = true, _splitIncludeSelf = true, _hadSplit = false;
  List<SplitShareDraft> _debtors = const [];
  List<ReceivableEntry> _settled = const [];
  Map<String, TransactionEntry> _extraSettlementTxs = const {};

  bool get _isPocketTx => widget.transaction.externalRef?.startsWith('pocket_') ?? false;
  bool get _isReimbursement =>
      SplitBillService.isReimbursementTransaction(widget.transaction) ||
      SplitBillService.isBarterSettlementTransaction(widget.transaction);
  bool get _canSplit => _type == 'expense' && !_isPocketTx && !_isReimbursement;
  double get _settledSum => _settled.fold<double>(0.0, (s, r) => s + (r.amount.isFinite ? r.amount : 0.0));

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(text: AppCurrency.formatInputOf(context, widget.transaction.amount));
    _notesController = TextEditingController(text: widget.transaction.notes ?? '');
    _type = widget.transaction.type;
    _walletId = widget.transaction.walletId;
    _categoryId = widget.transaction.categoryId;
    _destinationWalletId = widget.transaction.destinationWalletId;
    final bloc = context.read<FinanceBloc>();
    final state = bloc.state;
    final linked = state.receivables.where((r) => !r.isDeleted && r.transactionId == widget.transaction.id).toList();
    _settled = linked.where((r) => r.isSettled).toList();
    _debtors = linked.where((r) => !r.isSettled).map((r) => SplitShareDraft(debtorName: r.debtorName, amount: r.amount)).toList();
    _hadSplit = _settled.isNotEmpty || _debtors.isNotEmpty;
    _splitEnabled = _hadSplit;
    _splitEqual = _debtors.isEmpty;
    final inMemIds = {for (final t in state.transactions) t.id};
    final missing = _settled.map((r) => r.settlementTransactionId).whereType<String>().where((id) => !inMemIds.contains(id)).toSet();
    if (missing.isNotEmpty) {
      bloc.repository.getTransactionsByIds(missing, profileId: state.profile.id).then((rows) {
        if (!mounted || rows.isEmpty) return;
        setState(() => _extraSettlementTxs = {for (final t in rows) t.id: t});
      }).catchError((Object e, StackTrace st) {
        dev.log('Failed loading settlement txs', name: 'fibonanci.split', error: e, stackTrace: st);
      });
    }
  }

  @override
  void dispose() { _amountController.dispose(); _notesController.dispose(); super.dispose(); }

  void _saveChanges(BuildContext context) {
    final l10n = AppL10n.of(context);
    final newAmount = AppCurrency.parseInputOf(context, _amountController.text);
    if (newAmount <= 0) return;
    if (_type == 'transfer' && !_isPocketTx && (_destinationWalletId == null || _destinationWalletId == _walletId)) { AppSnackBar.showWarning(context, l10n.txEditInvalidWalletTitle, message: l10n.txEditInvalidWalletMsg); return; }
    if (!_canSplit && (_settled.isNotEmpty || _debtors.isNotEmpty)) { AppSnackBar.showWarning(context, l10n.txEditSplitActiveTitle, message: l10n.txEditSplitActiveMsg); return; }
    final avail = newAmount - _settledSum;
    if (_canSplit && _settled.isNotEmpty && avail < -0.01) { AppSnackBar.showWarning(context, 'Split Bill', message: l10n.txEditBelowSettledMsg); return; }
    List<SplitShareDraft>? splitShares;
    if (_canSplit && _splitEnabled && _debtors.isNotEmpty) {
      try {
        final resolved = resolveEffectiveSplitShares(totalAmount: avail.clamp(0.0, double.infinity), debtors: _debtors, isEqualSplit: _splitEqual, includeSelf: _splitIncludeSelf);
        splitShares = SplitBillService.validateShares(totalAmount: avail.clamp(0.0, double.infinity), shares: resolved);
      } on ArgumentError catch (e) { AppSnackBar.showWarning(context, 'Split Bill', message: '${e.message}'); return; }
    } else if (_canSplit && _hadSplit) { splitShares = const []; }
    context.read<FinanceBloc>().add(UpdateTransactionEvent(
      transactionId: widget.transaction.id, newAmount: newAmount,
      newCategoryId: _type == 'transfer' ? '11111111-1111-4111-8111-111111111111' : _categoryId,
      newNotes: _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null,
      newType: _type, newWalletId: _walletId, newDestinationWalletId: (_type == 'transfer' && !_isPocketTx) ? _destinationWalletId : null, splitShares: splitShares,
    ));
    if (widget.onSaved != null) { widget.onSaved!(); } else { Navigator.pop(context); }
    AppSnackBar.showSuccess(context, l10n.txUpdatedTitle, message: l10n.txUpdatedMsg);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final state = context.watch<FinanceBloc>().state;
    final l10n = AppL10n.of(context);
    final wallets = state.wallets, categories = state.categories;
    _walletId = wallets.any((w) => w.id == _walletId) ? _walletId : (wallets.isNotEmpty ? wallets.first.id : '');
    final destWallets = wallets.where((w) => w.id != _walletId).toList();
    if (!_isPocketTx && (_destinationWalletId == null || !destWallets.any((w) => w.id == _destinationWalletId))) {
      _destinationWalletId = destWallets.isNotEmpty ? destWallets.first.id : null;
    }
    final matchingCats = categories.where((c) => c.type == _type).toList();
    if (_type != 'transfer' && !matchingCats.any((c) => c.id == _categoryId)) _categoryId = matchingCats.isNotEmpty ? matchingCats.first.id : '';

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: widget.isInline ? Colors.transparent : AppColors.canvasCardSurface, borderRadius: widget.isInline ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(28))),
      child: Padding(
        padding: widget.isInline ? EdgeInsets.fromLTRB(20, 16, 20, 48 + bottomInset) : EdgeInsets.fromLTRB(24, 16, 24, 24 + bottomInset),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (!widget.isInline) ...[
              const ModalGrabHandle(padding: EdgeInsets.only(bottom: 14)),
              ModalHeader(title: l10n.txEditTitle, subtitle: l10n.txEditSubtitle, onClose: widget.onClose ?? () => Navigator.pop(context)),
            ],
            TransactionTypeToggle(selectedType: _type, onTypeChanged: (t) => setState(() {
              _type = t;
              final matching = categories.where((c) => c.type == t).toList();
              if (t != 'transfer' && !matching.any((c) => c.id == _categoryId)) _categoryId = matching.isNotEmpty ? matching.first.id : '';
            })),
            const SizedBox(height: 16),
            CurrencyAmountField(controller: _amountController),
            const SizedBox(height: 16),
            QuickWalletRow(
              label: _type == 'transfer' ? l10n.txQuickTransferFrom : l10n.txQuickEditAccount,
              trailingHint: wallets.length > 1 ? l10n.txQuickActiveFirst : null,
              wallets: sortWalletsByRecency(wallets, state.transactions, selectedWalletId: _walletId, pinSelectedFirst: true),
              selectedWalletId: _walletId, activeBackgroundColor: _type == 'transfer' ? AppColors.neoCyan : null,
              onSelected: (v) => setState(() => _walletId = v),
            ),
            if (_type == 'transfer' && !_isPocketTx) ...[
              const SizedBox(height: 10), const TransferFlowDivider(), const SizedBox(height: 8),
              QuickWalletRow(
                label: l10n.txQuickTransferTo,
                trailingHint: wallets.any((w) => w.id == _walletId) ? l10n.txQuickSourceHidden(wallets.firstWhere((w) => w.id == _walletId).name) : null,
                wallets: sortWalletsByRecency(destWallets, state.transactions, selectedWalletId: _destinationWalletId, pinSelectedFirst: true),
                selectedWalletId: _destinationWalletId, activeBackgroundColor: AppColors.neoCyan, onSelected: (v) => setState(() => _destinationWalletId = v),
              ),
            ] else if (_type != 'transfer') ...[
              const SizedBox(height: 16),
              QuickCategoryOrbs(categories: sortCategoriesByUsage(matchingCats, state.transactions), selectedCategoryId: _categoryId.isNotEmpty ? _categoryId : null, onSelected: (v) => setState(() => _categoryId = v)),
            ],
            const SizedBox(height: 12),
            AppTextField(controller: _notesController, hintText: l10n.hintNotesOptional, suffixIcon: NoteVoiceMicButton(controller: _notesController)),
            if (_canSplit) ...[
              const SizedBox(height: 8),
              TransactionSplitSection(
                enabled: _splitEnabled, isEqualSplit: _splitEqual, includeSelf: _splitIncludeSelf,
                walletName: wallets.where((w) => w.id == _walletId).firstOrNull?.name,
                amountController: _amountController, debtors: _debtors,
                recentDebtors: state.receivables.where((r) => !r.isDeleted).map((r) => r.debtorName).toList(),
                alreadySettledTotal: _settledSum,
                settledHeaderRows: buildSettledReceivableRows(
                  _settled, AppCurrency.of(context), l10n,
                  txById: {..._extraSettlementTxs, for (final t in state.transactions) t.id: t},
                  walletById: {for (final w in wallets) w.id: w},
                ),
                onToggleEnabled: (v) => setState(() => _splitEnabled = v), onModeChanged: (eq) => setState(() => _splitEqual = eq),
                onIncludeSelfChanged: (inc) => setState(() => _splitIncludeSelf = inc),
                onAddDebtor: (name) => setState(() => _debtors = [..._debtors, SplitShareDraft(debtorName: name, amount: 0)]),
                onRemoveDebtor: (i) => setState(() => _debtors = [..._debtors]..removeAt(i)),
                onCustomAmountChanged: (i, amt) => setState(() { final n = [..._debtors]; n[i] = n[i].copyWith(amount: amt); _debtors = n; }),
              ),
            ],
            const SizedBox(height: 20),
            TransactionDetailComponents.buildActionButtons(context: context, onSave: () => _saveChanges(context), onCancel: widget.onClose),
            const SizedBox(height: 14),
            SlideToDeleteButton(label: l10n.txDeleteLabel, onSlideComplete: () => TransactionDetailComponents.executeDelete(context, widget.transaction.id, onDeleted: widget.onDeleted)),
          ]),
        ),
      ),
    );
  }
}
