import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/formatters/app_currency.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/pocket_ledger_matcher.dart';
import '../../domain/services/split_bill_service.dart';
import '../theme/app_colors.dart';

/// Pure totals pair for inline income/expense summary strips.
class InlineCashflowTotals {
  final double income;
  final double expense;

  const InlineCashflowTotals({required this.income, required this.expense});

  bool get isEmpty => income <= 0 && expense <= 0;

  static InlineCashflowTotals fromTransactions(
    List<TransactionEntry> transactions, {
    List<ReceivableEntry> receivables = const [],
  }) {
    if (transactions.isEmpty) {
      return const InlineCashflowTotals(income: 0, expense: 0);
    }
    final recTotals = SplitBillService.totalsByTransaction(receivables);
    var totalIn = 0.0;
    var totalOut = 0.0;
    for (final tx in transactions) {
      if (tx.isDeleted || !tx.amount.isFinite || tx.amount <= 0) continue;
      if (PocketLedgerMatcher.isPocketRef(tx.externalRef)) continue;
      if (tx.type == 'income' && !SplitBillService.isReimbursementTransaction(tx)) {
        totalIn += tx.amount;
      } else if (tx.type == 'expense') {
        totalOut += SplitBillService.effectiveExpenseAmount(tx, recTotals);
      }
    }
    return InlineCashflowTotals(income: totalIn, expense: totalOut);
  }
}

/// Minimalist borderless inline strip displaying income & expense totals
/// with tabular figures matching [WalletCashflowSummary] visual tokens.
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
    final showIn = showZero || income > 0;
    final showOut = showZero || expense > 0;
    if (!showIn && !showOut) return const SizedBox.shrink();

    final fmt = AppCurrency.of(context);
    final outColor = AppColors.isDark ? AppColors.neoCoral : AppColors.statusDeficit;

    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 14,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (showIn)
                  _item(
                    key: const Key('inline_cashflow_in'),
                    text: '+${fmt.format(income.isFinite && income > 0 ? income : 0)}',
                    color: AppColors.textIncome,
                  ),
                if (showOut)
                  _item(
                    key: const Key('inline_cashflow_out'),
                    text: '-${fmt.format(expense.isFinite && expense > 0 ? expense : 0)}',
                    color: outColor,
                  ),
              ],
            ),
          ),
          if (trailingLabel != null) ...[
            const SizedBox(width: 8),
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

  Widget _item({required Key key, required String text, required Color color}) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 6),
          Text(
            text,
            key: key,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      );
}
