import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/formatters/app_currency.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/pocket_ledger_matcher.dart';
import '../../domain/services/split_bill_service.dart';
import '../theme/app_colors.dart';

/// Pure totals pair for inline income/expense summary strips (global or wallet-scoped).
class InlineCashflowTotals {
  final double income;
  final double expense;

  const InlineCashflowTotals({required this.income, required this.expense});

  bool get isEmpty => income <= 0 && expense <= 0;
  double get net => income - expense;

  static bool _isPocketWithdrawRef(TransactionEntry tx) =>
      tx.destinationWalletId == null && PocketLedgerMatcher.isPocketRef(tx.externalRef) && PocketLedgerMatcher.isWithdrawal(tx);

  static bool _isWalletTransferIn(TransactionEntry tx, String walletId) =>
      tx.type == 'transfer' &&
      ((tx.destinationWalletId == walletId && tx.walletId != walletId) || (tx.walletId == walletId && _isPocketWithdrawRef(tx)));

  static bool _isWalletTransferOut(TransactionEntry tx, String walletId) =>
      tx.type == 'transfer' && tx.walletId == walletId && tx.destinationWalletId != walletId && !_isPocketWithdrawRef(tx);

  static InlineCashflowTotals fromTransactions(
    List<TransactionEntry> transactions, {
    List<ReceivableEntry> receivables = const [],
    String? walletId,
  }) {
    if (transactions.isEmpty) {
      return const InlineCashflowTotals(income: 0, expense: 0);
    }
    final recTotals = walletId == null ? SplitBillService.totalsByTransaction(receivables) : const <String, double>{};
    var totalIn = 0.0;
    var totalOut = 0.0;
    for (final tx in transactions) {
      if (tx.isDeleted || !tx.amount.isFinite || tx.amount <= 0) continue;
      if (walletId != null) {
        if (tx.type == 'transfer' && tx.destinationWalletId == tx.walletId) continue;
        final isIn = (tx.type == 'income' && tx.walletId == walletId) || _isWalletTransferIn(tx, walletId);
        final isOut =
            (!SplitBillService.isBarterSettlementTransaction(tx) && tx.type == 'expense' && tx.walletId == walletId) ||
                _isWalletTransferOut(tx, walletId);
        if (isIn) totalIn += tx.amount;
        if (isOut) totalOut += tx.amount;
      } else {
        if (PocketLedgerMatcher.isPocketRef(tx.externalRef)) continue;
        if (tx.type == 'income' && !SplitBillService.isReimbursementTransaction(tx)) {
          totalIn += tx.amount;
        } else if (tx.type == 'expense') {
          totalOut += SplitBillService.effectiveExpenseAmount(tx, recTotals);
        }
      }
    }
    return InlineCashflowTotals(income: totalIn, expense: totalOut);
  }
}

/// Minimalist single-row inline strip displaying income & expense totals with tabular figures.
class InlineCashflowStrip extends StatelessWidget {
  final double income;
  final double expense;
  final String? trailingLabel;
  final bool showZero;
  final EdgeInsetsGeometry padding;

  const InlineCashflowStrip({
    super.key,
    required this.income,
    required this.expense,
    this.trailingLabel,
    this.showZero = false,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final safeIn = income.isFinite && income > 0 ? income : 0.0;
    final safeOut = expense.isFinite && expense > 0 ? expense : 0.0;
    final showIn = showZero || safeIn > 0;
    final showOut = showZero || safeOut > 0;
    if (!showIn && !showOut) return const SizedBox.shrink();

    final fmt = AppCurrency.of(context);
    final outColor = AppColors.isDark ? AppColors.neoCoral : AppColors.statusDeficit;

    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showIn)
                    _item(
                      key: const Key('inline_cashflow_in'),
                      text: '+${fmt.format(safeIn)}',
                      color: AppColors.textIncome,
                    ),
                  if (showIn && showOut) const SizedBox(width: 14),
                  if (showOut)
                    _item(
                      key: const Key('inline_cashflow_out'),
                      text: '-${fmt.format(safeOut)}',
                      color: outColor,
                    ),
                ],
              ),
            ),
          ),
          if (trailingLabel != null) ...[
            const SizedBox(width: 10),
            Text(
              trailingLabel!,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _item({required Key key, required String text, required Color color}) => Text(
        text,
        key: key,
        maxLines: 1,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );
}
