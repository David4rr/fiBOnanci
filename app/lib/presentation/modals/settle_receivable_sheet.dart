import 'dart:developer' as dev;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../bloc/finance/finance_bloc.dart';
import '../../bloc/finance/finance_event.dart';
import '../../core/formatters/app_currency.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../core/native_bridge/notification_bridge.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/split_bill_service.dart';
import '../theme/app_colors.dart';
import '../widgets/common/common_widgets.dart';
import 'settle_receivable_controls.dart';

class SettleReceivableSheet extends StatefulWidget {
  final ReceivableEntry receivable;
  final List<WalletEntry> wallets;
  final bool isInline;
  final VoidCallback? onDone;

  const SettleReceivableSheet({super.key, required this.receivable, required this.wallets, this.isInline = false, this.onDone});

  static Future<void> show(BuildContext context, {required ReceivableEntry receivable, required List<WalletEntry> wallets}) {
    final bloc = context.read<FinanceBloc>();
    return showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider<FinanceBloc>.value(value: bloc, child: SettleReceivableSheet(receivable: receivable, wallets: wallets)),
    );
  }

  @override
  State<SettleReceivableSheet> createState() => _SettleReceivableSheetState();
}

class _SettleReceivableSheetState extends State<SettleReceivableSheet> {
  final _barterNoteCtrl = TextEditingController();
  bool _isBarter = false, _userPickedWallet = false;
  String? _targetWalletId;
  String? _barterCategoryId;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<FinanceBloc>();
    final state = bloc.state;
    final expenseCats = state.categories.where((c) => !c.isDeleted && c.type == 'expense').toList();
    final parentTx = state.transactions.where((t) => t.id == widget.receivable.transactionId).firstOrNull;
    if (parentTx != null && widget.wallets.any((w) => w.id == parentTx.walletId)) {
      _targetWalletId = parentTx.walletId;
    } else if (widget.wallets.isNotEmpty) {
      _targetWalletId = widget.wallets.first.id;
      if (parentTx == null) {
        bloc.repository.getTransactionsByIds([widget.receivable.transactionId], profileId: state.profile.id).then((rows) {
          final p = rows.firstOrNull;
          if (!mounted || _userPickedWallet || p == null || !widget.wallets.any((w) => w.id == p.walletId)) return;
          setState(() => _targetWalletId = p.walletId);
        }).catchError((Object e, StackTrace st) {
          dev.log('Failed loading parent tx for settle default', name: 'fibonanci.split', error: e, stackTrace: st);
        });
      }
    }
    if (parentTx != null && expenseCats.any((c) => c.id == parentTx.categoryId)) {
      _barterCategoryId = parentTx.categoryId;
    } else if (expenseCats.isNotEmpty) {
      _barterCategoryId = expenseCats.first.id;
    }
  }

  @override
  void dispose() {
    _barterNoteCtrl.dispose();
    super.dispose();
  }

  String _reminderMessage(BuildContext context) {
    final fmt = AppCurrency.of(context).format(widget.receivable.amount);
    return SplitBillService.buildWhatsAppReminder(
      debtorName: widget.receivable.debtorName, formattedAmount: fmt,
      description: widget.receivable.note, localeCode: AppL10n.of(context).localeName,
    );
  }

  Future<void> _copyReminder({bool openWhatsApp = false}) async {
    final l10n = AppL10n.of(context);
    final msg = _reminderMessage(context);
    await Clipboard.setData(ClipboardData(text: msg));
    if (openWhatsApp) await NotificationBridge.openUrl(SplitBillService.buildWhatsAppUri(msg).toString());
    if (!mounted) return;
    AppSnackBar.showSuccess(context, l10n.settleReminderCopied, message: msg);
  }

  void _finish() => widget.isInline ? widget.onDone?.call() : Navigator.of(context).pop();

  void _confirmSettle() {
    final l10n = AppL10n.of(context);
    final bloc = context.read<FinanceBloc>();
    if (_isBarter) {
      final note = _barterNoteCtrl.text.trim();
      bloc.add(SettleReceivableBarterEvent(
        receivableId: widget.receivable.id,
        categoryId: _barterCategoryId,
        note: note.isNotEmpty ? note : null,
      ));
      _finish();
      AppSnackBar.showSuccess(context, l10n.settleOffsetDoneTitle, message: l10n.settleOffsetDoneMsg);
      return;
    }
    final walletId = _targetWalletId;
    if (walletId == null) return;
    bloc.add(SettleReceivableEvent(receivableId: widget.receivable.id, targetWalletId: walletId));
    _finish();
    AppSnackBar.showSuccess(context, l10n.settlePaidDoneTitle, message: l10n.settlePaidDoneMsg);
  }

  Future<void> _confirmDelete() async {
    final l10n = AppL10n.of(context);
    final ok = await AppConfirmationDialog.show(
      context,
      title: l10n.settleDeleteTitle,
      content: l10n.settleDeleteContent(widget.receivable.debtorName),
      confirmText: l10n.txDeleteConfirm,
    );
    if (ok != true || !mounted) return;
    context.read<FinanceBloc>().add(DeleteReceivableEvent(widget.receivable.id));
    _finish();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isEn = l10n.localeName.startsWith('en');
    final r = widget.receivable;
    final expenseCats = context.watch<FinanceBloc>().state.categories.where((c) => !c.isDeleted && c.type == 'expense').toList();
    final dateStr = DateFormat('d MMM yyyy', isEn ? 'en_US' : 'id_ID').format(r.createdAt.toLocal());
    final subtitle = (r.note?.isNotEmpty == true) ? '${r.note} • $dateStr' : dateStr;
    final canConfirm = _isBarter || _targetWalletId != null;

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.isInline) ...[
          const Center(child: ModalGrabHandle()),
          const SizedBox(height: 12),
          ModalHeader(title: r.debtorName, subtitle: subtitle, padding: EdgeInsets.zero, onClose: () => Navigator.pop(context)),
          const SizedBox(height: 16),
        ],
        Text(
          AppCurrency.of(context).format(r.amount),
          style: GoogleFonts.plusJakartaSans(fontSize: 30, fontWeight: FontWeight.w800, color: AppColors.textAccent, letterSpacing: -0.8, fontFeatures: const [FontFeature.tabularFigures()]),
        ),
        const SizedBox(height: 16),
        SettleModeBar(isEn: isEn, isBarter: _isBarter, onChanged: (b) => setState(() => _isBarter = b)),
        const SizedBox(height: 16),
        if (_isBarter)
          SettleBarterFields(
            isEn: isEn, expenseCategories: expenseCats, selectedCategoryId: _barterCategoryId,
            onCategoryChanged: (v) => setState(() => _barterCategoryId = v), noteController: _barterNoteCtrl,
          )
        else ...[
          Text(
            l10n.settleDepositHeader,
            style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.textSubtle, letterSpacing: 1.0),
          ),
          const SizedBox(height: 8),
          AppDropdownField<String>(
            value: _targetWalletId, hintText: l10n.txSelectAccount, onChanged: (v) => setState(() { _userPickedWallet = true; _targetWalletId = v; }),
            options: widget.wallets.map((w) => AppDropdownOption<String>(value: w.id, label: w.name, accentColor: AppColors.textAccent, leading: const Icon(Icons.account_balance_wallet_outlined, size: 18))).toList(),
          ),
        ],
        const SizedBox(height: 18),
        PrimaryActionButton(
          key: const Key('confirm_settle_receivable_btn'),
          text: _isBarter ? l10n.settleMarkOffsetBtn : l10n.settleMarkPaidBtn,
          onPressed: canConfirm ? _confirmSettle : null,
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          spacing: 8,
          runSpacing: 4,
          children: [
            TextButton.icon(key: const Key('sheet_copy_wa_btn'), onPressed: () => _copyReminder(), icon: Icon(Icons.copy_rounded, size: 15, color: AppColors.textMuted), label: Text(l10n.settleCopyWa, style: TextStyle(fontSize: 12, color: AppColors.textWhite))),
            TextButton.icon(key: const Key('sheet_open_wa_btn'), onPressed: () => _copyReminder(openWhatsApp: true), icon: Icon(Icons.chat_bubble_outline_rounded, size: 15, color: AppColors.textIncome), label: Text('WhatsApp', style: TextStyle(fontSize: 12, color: AppColors.textIncome))),
            TextButton(key: const Key('sheet_delete_receivable_btn'), onPressed: _confirmDelete, child: Text(l10n.txDeleteConfirm, style: const TextStyle(fontSize: 12, color: AppColors.neoCoral))),
          ],
        ),
      ],
    );
    return widget.isInline ? body : ModalSheetScaffold(child: body);
  }
}
