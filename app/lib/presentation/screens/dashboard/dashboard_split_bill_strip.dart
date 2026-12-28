import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/split_bill_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import '../../widgets/dashboard/dashboard_v2_painters.dart';

/// Compact V2 single-line Split Bill reminder strip with Y-split branch linework.
class DashboardSplitBillStrip extends StatelessWidget {
  final List<ReceivableEntry> pendingReceivables;
  final bool isBalanceHidden;
  final VoidCallback? onTap;

  const DashboardSplitBillStrip({
    super.key,
    required this.pendingReceivables,
    required this.isBalanceHidden,
    this.onTap,
  });

  String _initialFor(String raw) {
    final trimmed = raw.trim();
    return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    if (pendingReceivables.isEmpty) return const SizedBox.shrink();
    final l10n = AppL10n.of(context);
    final fmt = AppCurrency.of(context);
    final isDark = AppColors.isDark;
    final bg = isDark ? const Color(0xFF1A1312) : const Color(0xFFF9ECE7);
    final border = isDark ? AppColors.neoCoral.withValues(alpha: 0.14) : const Color(0xFFDC4C2E).withValues(alpha: 0.16);
    final titleColor = isDark ? const Color(0xFFF5D0C7) : const Color(0xFF4A1B10);
    final subColor = isDark ? const Color(0xFFB88B81) : const Color(0xFF7D483C);
    final amountColor = isDark ? const Color(0xFFFF9178) : const Color(0xFFB9381D);
    final coral = isDark ? AppColors.neoCoral : const Color(0xFFDC4C2E);

    final total = SplitBillService.totalPendingReceivables(pendingReceivables);
    final names = pendingReceivables.take(2).map((r) => r.debtorName.trim()).where((s) => s.isNotEmpty).toList();
    final remaining = pendingReceivables.length - names.length;
    final namesSummary = names.isEmpty
        ? l10n.dashboardSplitPendingCount(pendingReceivables.length)
        : (remaining > 0 ? '${names.join(', ')} +$remaining' : names.join(', '));

    final avatars = pendingReceivables.take(2).toList();
    final extra = pendingReceivables.length - avatars.length;
    final amountStyle = GoogleFonts.plusJakartaSans(
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      color: amountColor,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return GestureDetector(
      key: const Key('dashboard_card_split'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 46,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: 1),
          ),
          child: CustomPaint(
            painter: SplitBranchMotifPainter(color: coral),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  _MiniAvatarStack(
                    initials: [for (final r in avatars) _initialFor(r.debtorName)],
                    extraCount: extra,
                    ringColor: bg,
                    extraBg: coral,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: l10n.dashboardCardSplit, style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w700, color: titleColor)),
                          TextSpan(text: '  ·  $namesSummary', style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w400, color: subColor)),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    identifier: 'dashboard_cashflow_split',
                    container: true,
                    child: isBalanceHidden
                        ? PeekableBalanceText(text: fmt.format(total), isHidden: true, style: amountStyle, iconColor: amountColor, iconSize: 12)
                        : Text(fmt.format(total), maxLines: 1, style: amountStyle),
                  ),
                  const SizedBox(width: 3),
                  Icon(Icons.chevron_right_rounded, size: 15, color: amountColor),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniAvatarStack extends StatelessWidget {
  final List<String> initials;
  final int extraCount;
  final Color ringColor, extraBg;
  const _MiniAvatarStack({required this.initials, required this.extraCount, required this.ringColor, required this.extraBg});

  @override
  Widget build(BuildContext context) {
    final total = initials.length + (extraCount > 0 ? 1 : 0);
    if (total == 0) return const SizedBox.shrink();
    const size = 22.0;
    const step = 14.0;
    return SizedBox(
      width: size + (total - 1) * step,
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < initials.length; i++)
            Positioned(
              left: i * step,
              child: _dot(initials[i], i == 0 ? const Color(0xFF1E212B) : const Color(0xFF3B4454), Colors.white, false),
            ),
          if (extraCount > 0)
            Positioned(
              left: initials.length * step,
              child: _dot('+$extraCount', extraBg, AppColors.textDarkPrimary, true),
            ),
        ],
      ),
    );
  }

  Widget _dot(String label, Color bg, Color fg, bool isExtra) => Container(
    width: 22,
    height: 22,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: bg, shape: BoxShape.circle, border: Border.all(color: ringColor, width: 1.5)),
    child: Text(label, maxLines: 1, style: GoogleFonts.plusJakartaSans(fontSize: isExtra ? 7.8 : 8.5, fontWeight: FontWeight.w800, color: fg)),
  );
}
