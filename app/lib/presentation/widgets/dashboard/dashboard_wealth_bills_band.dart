import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/safe_to_spend_service.dart';
import '../../theme/app_colors.dart';
import '../common/common_widgets.dart';
import 'dashboard_bill_progress.dart';
import 'dashboard_v2_painters.dart';

/// Open borderless 50/50 hairline band for Total Kekayaan and Tagihan.
class DashboardWealthBillsBand extends StatelessWidget {
  final SafeToSpendMetrics metrics;
  final List<WalletEntry> wallets;
  final List<SubscriptionEntry> subscriptions;
  final NumberFormat currencyFormatter;
  final bool isBalanceHidden;
  final DateTime referenceDate;
  final int cycleDay;
  final VoidCallback onTapWealth;
  final VoidCallback onTapBills;

  const DashboardWealthBillsBand({
    super.key,
    required this.metrics,
    required this.wallets,
    required this.subscriptions,
    required this.currencyFormatter,
    required this.isBalanceHidden,
    required this.referenceDate,
    required this.cycleDay,
    required this.onTapWealth,
    required this.onTapBills,
  });

  String _fmt(double amount) => currencyFormatter.format(amount.isFinite ? amount : 0.0);

  Widget _buildAmount(double value, TextStyle style) {
    if (isBalanceHidden) {
      return PeekableBalanceText(text: _fmt(value), isHidden: true, style: style, iconColor: AppColors.textMuted, iconSize: 13.5);
    }
    return AnimatedCountingText(
      value: value.isFinite ? value : 0.0,
      formatter: _fmt,
      animateOnMount: false,
      respectPrivacyMask: false,
      duration: const Duration(milliseconds: 380),
      style: style,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isDark = AppColors.isDark;
    final hairline = isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFF111317).withValues(alpha: 0.09);
    final ringTrack = isDark ? Colors.white.withValues(alpha: 0.11) : const Color(0xFF111317).withValues(alpha: 0.10);
    final coralText = isDark ? const Color(0xFFFF9178) : const Color(0xFFB9381D);
    final coralRing = isDark ? AppColors.neoCoral : const Color(0xFFDC4C2E);
    final mintAccent = isDark ? AppColors.neoMint : AppColors.textIncome;
    final activeWalletCount = wallets.where((w) => !w.isDeleted).length;

    final billProgress = CycleBillProgress.compute(
      wallets: wallets,
      subscriptions: subscriptions,
      metrics: metrics,
      referenceDate: referenceDate,
      cycleDay: cycleDay,
    );
    final effectivePending = billProgress.total > 0 ? billProgress.pending : metrics.pendingBillsCount;
    final billSubText = effectivePending > 0
        ? l10n.dashboardBillsUnpaidCount(effectivePending)
        : (billProgress.total > 0 ? l10n.dashboardBillsAllPaid : l10n.dashboardBillsNone);
    final billSubColor = effectivePending > 0 ? coralText : (billProgress.total > 0 ? mintAccent : AppColors.textSubtle);
    final ringColor = effectivePending > 0 ? coralRing : mintAccent;

    final valueStyle = GoogleFonts.plusJakartaSans(
      fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.textPrimary, letterSpacing: -0.4,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final labelStyle = GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w500, color: AppColors.textMuted);

    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: hairline), bottom: BorderSide(color: hairline))),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: GestureDetector(
                key: const Key('dashboard_band_wealth'),
                behavior: HitTestBehavior.opaque,
                onTap: onTapWealth,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(2, 13, 14, 13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(children: [
                        Expanded(child: Text(l10n.dashboardTotalWealth, maxLines: 1, overflow: TextOverflow.ellipsis, style: labelStyle)),
                        Icon(Icons.chevron_right_rounded, size: 15, color: AppColors.textSubtle),
                      ]),
                      const SizedBox(height: 5),
                      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _buildAmount(metrics.totalRealBalance, valueStyle)),
                      const SizedBox(height: 5),
                      Row(children: [
                        Expanded(child: Text(l10n.dashboardActiveWalletsCount(activeWalletCount), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 10, color: AppColors.textSubtle))),
                        const SizedBox(width: 6),
                        SizedBox(width: 38, height: 14, child: CustomPaint(painter: WealthContourPainter(color: mintAccent, hasBalance: metrics.totalRealBalance > 0))),
                      ]),
                    ],
                  ),
                ),
              ),
            ),
            Center(child: Container(width: 1, height: 48, color: hairline)),
            Expanded(
              child: GestureDetector(
                key: const Key('dashboard_band_bills'),
                behavior: HitTestBehavior.opaque,
                onTap: onTapBills,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 13, 2, 13),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(l10n.dashboardBillsLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: labelStyle),
                            const SizedBox(height: 5),
                            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _buildAmount(metrics.pendingBills, valueStyle)),
                            const SizedBox(height: 5),
                            Text(billSubText, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 10, fontWeight: FontWeight.w600, color: billSubColor)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 34, height: 34,
                        child: CustomPaint(
                          painter: BillProgressRingPainter(progress: billProgress.ratio, trackColor: ringTrack, activeColor: billProgress.total > 0 ? ringColor : ringTrack),
                          child: Center(
                            child: Text(
                              billProgress.total > 0 ? '${billProgress.paid}/${billProgress.total}' : '0',
                              style: GoogleFonts.plusJakartaSans(fontSize: 8.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary, fontFeatures: const [FontFeature.tabularFigures()]),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
