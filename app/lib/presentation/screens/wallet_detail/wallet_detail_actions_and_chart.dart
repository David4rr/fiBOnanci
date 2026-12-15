import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../data/database/app_database.dart';
import '../../../domain/services/cashflow_analytics_service.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../modals/edit_balance_modal.dart';
import '../../theme/app_colors.dart';
import '../../widgets/inline_cashflow_strip.dart';
import '../../widgets/transaction_modal.dart';
import '../../widgets/trend_spline_chart.dart';
import 'tactile_hero_card.dart';

class WalletDetailActionsAndChart extends StatelessWidget {
  final WalletEntry wallet;
  final Color cardColor;
  final List<TransactionEntry> transactions;
  final VoidCallback? onEditBalance;
  final VoidCallback? onAddTransaction;

  const WalletDetailActionsAndChart({
    super.key,
    required this.wallet,
    required this.cardColor,
    required this.transactions,
    this.onEditBalance,
    this.onAddTransaction,
  });
  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final hasActivity = wallet.balance > 0 ||
        transactions.any((t) => t.walletId == wallet.id || t.destinationWalletId == wallet.id);
    final incomeSeries = hasActivity
        ? CashflowAnalyticsService.compute30DaySeries(transactions, type: 'income', walletId: wallet.id)
        : const <double>[];
    final expenseSeries = hasActivity
        ? CashflowAnalyticsService.compute30DaySeries(transactions, type: 'expense', walletId: wallet.id)
        : const <double>[];
    final income30d = incomeSeries.fold<double>(0.0, (s, v) => s + v);
    final expense30d = expenseSeries.fold<double>(0.0, (s, v) => s + v);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: PressableScale(
                  onTap: onEditBalance ?? () => EditBalanceModal.show(context, wallet),
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.canvasCardSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.canvasBorder, width: 0.8),
                    ),
                    child: Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.tune_rounded, size: 15, color: AppColors.textWhite),
                          const SizedBox(width: 8),
                          Text(l10n.walletActionEditBalance, style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textWhite)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PressableScale(
                  onTap: onAddTransaction ?? () => TransactionModal.show(context, initialWalletId: wallet.id),
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.neoMint,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(color: AppColors.neoMint.withValues(alpha: 0.28), blurRadius: 16, offset: const Offset(0, 4)),
                      ],
                    ),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(l10n.walletActionLogTx, style: GoogleFonts.plusJakartaSans(color: AppColors.textDarkPrimary, fontWeight: FontWeight.w800, fontSize: 13)),
                              const SizedBox(width: 8),
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.textDarkPrimary.withValues(alpha: 0.15)),
                                child: const Icon(Icons.add_rounded, size: 14, color: AppColors.textDarkPrimary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (hasActivity) ...[
          const SizedBox(height: 16),
          InlineCashflowStrip(
            income: income30d,
            expense: expense30d,
            showZero: true,
            trailingLabel: l10n.localeName.startsWith('en') ? 'Last 30 days' : '30 hari terakhir',
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: RepaintBoundary(
              child: TrendSplineChart(
                incomeValues: incomeSeries,
                expenseValues: expenseSeries,
                labels: CashflowAnalyticsService.compute30DayLabels(),
                lineColor: cardColor,
                headline: 'Tren Mutasi ${wallet.name}',
                subtitle: '30 Hari Terakhir',
                height: 100,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
