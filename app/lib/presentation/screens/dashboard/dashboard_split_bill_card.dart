import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/split_bill_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';

/// Bold warm Coral Split Bill card completing the Lime / Obsidian / Coral trio.
class SplitBillCarouselCard extends StatelessWidget {
  final List<ReceivableEntry> pendingReceivables;
  final NumberFormat fmt;
  final bool isBalanceHidden;
  final VoidCallback? onTap;

  const SplitBillCarouselCard({
    super.key,
    required this.pendingReceivables,
    required this.fmt,
    required this.isBalanceHidden,
    this.onTap,
  });

  String _initialFor(String raw) {
    final trimmed = raw.trim();
    return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final total = SplitBillService.totalPendingReceivables(pendingReceivables);
    final valueText = fmt.format(total);
    const ink = AppColors.textDarkPrimary;
    const mutedInk = AppColors.textDarkSecondary;
    final heroStyle = GoogleFonts.plusJakartaSans(
      fontSize: 21,
      fontWeight: FontWeight.w800,
      color: ink,
      letterSpacing: -0.7,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final namesLine = pendingReceivables.take(2).map((r) => r.debtorName.trim()).where((s) => s.isNotEmpty).join(', ');
    final avatars = pendingReceivables.take(3).toList();
    final extra = pendingReceivables.length - avatars.length;

    return GestureDetector(
      key: const Key('dashboard_card_split'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        decoration: BoxDecoration(
          color: AppColors.neoCoral,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.call_split_rounded, size: 15, color: ink),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    l10n.dashboardCardSplit,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: mutedInk),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              identifier: 'dashboard_cashflow_split',
              container: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: isBalanceHidden
                    ? PeekableBalanceText(text: valueText, isHidden: true, style: heroStyle, iconSize: 16)
                    : Text(valueText, maxLines: 1, style: heroStyle),
              ),
            ),
            const Spacer(),
            if (namesLine.isNotEmpty) ...[
              Text(
                namesLine,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w700, color: ink),
              ),
              const SizedBox(height: 6),
            ],
            Row(
              children: [
                _AvatarStack(initials: [for (final r in avatars) _initialFor(r.debtorName)], extraCount: extra),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.dashboardSplitPendingCount(pendingReceivables.length),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: GoogleFonts.plusJakartaSans(fontSize: 10, fontWeight: FontWeight.w700, color: mutedInk),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AvatarStack extends StatelessWidget {
  final List<String> initials;
  final int extraCount;
  const _AvatarStack({required this.initials, required this.extraCount});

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
              child: _AvatarDot(label: initials[i], isExtra: false),
            ),
          if (extraCount > 0)
            Positioned(
              left: initials.length * step,
              child: _AvatarDot(label: '+$extraCount', isExtra: true),
            ),
        ],
      ),
    );
  }
}

class _AvatarDot extends StatelessWidget {
  final String label;
  final bool isExtra;
  const _AvatarDot({required this.label, required this.isExtra});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isExtra ? AppColors.textDarkPrimary : AppColors.textDarkPrimary.withValues(alpha: 0.88),
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.neoCoral, width: 1.5),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: GoogleFonts.plusJakartaSans(
          fontSize: isExtra ? 8.5 : 9.5,
          fontWeight: FontWeight.w800,
          color: isExtra ? AppColors.neoCoral : Colors.white,
        ),
      ),
    );
  }
}
