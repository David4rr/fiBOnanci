import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';

/// Flow column inside the V2 Arus Kas Hari Ini card (Masuk or Keluar).
class CashflowFigureColumn extends StatelessWidget {
  final Key tapKey;
  final Key valueKey;
  final String semanticsId;
  final String label;
  final String amountText;
  final IconData icon;
  final Color iconColor;
  final Color labelColor;
  final Color valueColor;
  final bool isRightAligned;
  final bool isBalanceHidden;
  final VoidCallback? onTap;

  const CashflowFigureColumn({
    super.key,
    required this.tapKey,
    required this.valueKey,
    required this.semanticsId,
    required this.label,
    required this.amountText,
    required this.icon,
    required this.iconColor,
    required this.labelColor,
    required this.valueColor,
    required this.isRightAligned,
    required this.isBalanceHidden,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.plusJakartaSans(
      fontSize: 17.5,
      fontWeight: FontWeight.w800,
      color: valueColor,
      letterSpacing: -0.45,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final labelText = Text(label, style: GoogleFonts.plusJakartaSans(fontSize: 10, fontWeight: FontWeight.w500, color: labelColor));
    final arrow = Icon(icon, size: 11.5, color: iconColor);

    return GestureDetector(
      key: tapKey,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: isRightAligned ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: isRightAligned ? [labelText, const SizedBox(width: 3), arrow] : [arrow, const SizedBox(width: 3), labelText],
          ),
          const SizedBox(height: 2),
          Semantics(
            identifier: semanticsId,
            container: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: isRightAligned ? Alignment.centerRight : Alignment.centerLeft,
              child: isBalanceHidden
                  ? PeekableBalanceText(
                      key: valueKey,
                      text: amountText,
                      isHidden: true,
                      textAlign: isRightAligned ? TextAlign.right : TextAlign.left,
                      mainAxisAlignment: isRightAligned ? MainAxisAlignment.end : MainAxisAlignment.start,
                      style: style,
                      iconSize: 13.5,
                    )
                  : Text(amountText, key: valueKey, maxLines: 1, style: style),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sleek proportional balance ribbon separating inflow and outflow with a center node.
class PrecisionCashflowRibbon extends StatelessWidget {
  final double earning, spending;
  final Color mint, coral, track;
  const PrecisionCashflowRibbon({
    super.key,
    required this.earning,
    required this.spending,
    required this.mint,
    required this.coral,
    required this.track,
  });

  @override
  Widget build(BuildContext context) {
    final total = earning + spending;
    if (total <= 0) {
      return Container(height: 3.5, width: double.infinity, decoration: BoxDecoration(color: track, borderRadius: BorderRadius.circular(999)));
    }
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth.isFinite ? c.maxWidth : 0.0;
        if (earning <= 0 || spending <= 0) {
          return Container(height: 4.5, width: double.infinity, decoration: BoxDecoration(color: earning > 0 ? mint : coral, borderRadius: BorderRadius.circular(999)));
        }
        const nodeGap = 12.0;
        final usable = (w - nodeGap).clamp(0.0, w);
        final inW = (usable * (earning / total)).clamp(10.0, (usable - 10.0).clamp(10.0, usable));
        final outW = (usable - inW).clamp(0.0, usable);
        return Row(
          children: [
            Container(width: inW, height: 4.5, decoration: BoxDecoration(color: mint, borderRadius: BorderRadius.circular(999))),
            SizedBox(
              width: nodeGap,
              child: Center(child: Container(width: 5.5, height: 5.5, decoration: BoxDecoration(color: AppColors.textPrimary.withValues(alpha: 0.36), shape: BoxShape.circle))),
            ),
            Container(width: outW, height: 4.5, decoration: BoxDecoration(color: coral, borderRadius: BorderRadius.circular(999))),
          ],
        );
      },
    );
  }
}
