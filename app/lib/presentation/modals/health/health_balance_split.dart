import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'health_audit_animations.dart';
import 'health_audit_palette.dart';

/// Cardless proportional asset duo; tap to toggle what each segment represents.
class HealthBalanceSplit extends StatefulWidget {
  final double liquidAssets;
  final double pocketReserves;
  final HealthAuditPalette palette;

  const HealthBalanceSplit({
    super.key,
    required this.liquidAssets,
    required this.pocketReserves,
    required this.palette,
  });

  @override
  State<HealthBalanceSplit> createState() => _HealthBalanceSplitState();
}

class _HealthBalanceSplitState extends State<HealthBalanceSplit> {
  String? _selectedSide;

  void _toggleSide(String side) {
    HapticFeedback.selectionClick();
    setState(() => _selectedSide = _selectedSide == side ? null : side);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final fmt = AppCurrency.of(context);
    final p = widget.palette;
    final safeLiquid = widget.liquidAssets.isFinite && widget.liquidAssets > 0 ? widget.liquidAssets : 0.0;
    final safePocket = widget.pocketReserves.isFinite && widget.pocketReserves > 0 ? widget.pocketReserves : 0.0;
    final total = safeLiquid + safePocket;
    final liquidRatio = total > 0 ? (safeLiquid / total).clamp(0.0, 1.0) : 0.5;
    final liquidPct = total > 0 ? (liquidRatio * 100).round() : 0;
    final pocketPct = total > 0 ? (100 - liquidPct) : 0;
    final leftFlex = total > 0 ? (liquidRatio * 1000).round().clamp(70, 930) : 500;
    final leftSelected = _selectedSide == 'liquid';
    final rightSelected = _selectedSide == 'pocket';
    final leftAlpha = _selectedSide == null || leftSelected ? 1.0 : 0.25;
    final rightAlpha = _selectedSide == null || rightSelected ? 1.0 : 0.25;
    final dur = healthAnimDuration(context, const Duration(milliseconds: 200));

    return Column(
      key: const ValueKey('health_balance_split_bar'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _toggleSide('liquid'),
                child: AnimatedOpacity(
                  duration: dur,
                  opacity: leftAlpha,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.healthBalanceLiquidShort, style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: leftSelected ? FontWeight.w700 : FontWeight.w500, color: leftSelected ? p.textPrimary : p.textMuted)),
                      const SizedBox(height: 2),
                      AnimatedCountingText(
                        value: widget.liquidAssets.isFinite ? widget.liquidAssets : 0.0,
                        formatter: fmt.format,
                        respectPrivacyMask: false,
                        style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w700, color: p.textPrimary, letterSpacing: -0.4, fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _toggleSide('pocket'),
                child: AnimatedOpacity(
                  duration: dur,
                  opacity: rightAlpha,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(l10n.healthBalancePocketShort, style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: rightSelected ? FontWeight.w700 : FontWeight.w500, color: rightSelected ? p.textPrimary : p.textMuted)),
                      const SizedBox(height: 2),
                      AnimatedCountingText(
                        value: safePocket,
                        formatter: fmt.format,
                        respectPrivacyMask: false,
                        style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w700, color: rightSelected ? p.textPrimary : p.textMuted, letterSpacing: -0.4, fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.0, end: 1.0),
          duration: healthAnimDuration(context, const Duration(milliseconds: 660)),
          curve: Curves.easeOutCubic,
          builder: (_, reveal, _) => LayoutBuilder(
            builder: (_, constraints) {
              const gap = 4.0;
              final usableW = (constraints.maxWidth - gap).clamp(0.0, double.infinity);
              final targetRatio = total > 0 ? (leftFlex / 1000.0) : 0.5;
              final leftW = usableW * targetRatio * reveal;
              final rightW = usableW * (1.0 - targetRatio) * reveal;
              final barColLeft = total > 0 ? p.balLiquid : AppColors.surfaceSubtle;
              final barColRight = total > 0 ? p.balPocket : AppColors.surfaceSubtle;
              return SizedBox(
                height: 14,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(height: 6, width: double.infinity, decoration: BoxDecoration(color: p.track.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(3))),
                    Row(children: [
                      GestureDetector(
                        key: const ValueKey('health_balance_left_seg'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _toggleSide('liquid'),
                        child: Container(
                          width: leftW,
                          height: 14,
                          alignment: Alignment.center,
                          child: AnimatedOpacity(
                            duration: dur,
                            opacity: leftAlpha,
                            child: AnimatedContainer(duration: dur, height: leftSelected ? 9 : 6, decoration: BoxDecoration(color: barColLeft, borderRadius: BorderRadius.circular(4.5))),
                          ),
                        ),
                      ),
                      const SizedBox(width: gap),
                      GestureDetector(
                        key: const ValueKey('health_balance_right_seg'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _toggleSide('pocket'),
                        child: Container(
                          width: rightW,
                          height: 14,
                          alignment: Alignment.center,
                          child: AnimatedOpacity(
                            duration: dur,
                            opacity: rightAlpha,
                            child: AnimatedContainer(duration: dur, height: rightSelected ? 9 : 6, decoration: BoxDecoration(color: barColRight, borderRadius: BorderRadius.circular(4.5))),
                          ),
                        ),
                      ),
                    ]),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            AnimatedOpacity(duration: dur, opacity: leftAlpha, child: Text(l10n.healthBalanceReadyPct(liquidPct), style: GoogleFonts.plusJakartaSans(fontSize: 9.5, fontWeight: leftSelected ? FontWeight.w700 : FontWeight.w500, color: leftSelected ? p.textPrimary : p.textSubtle, fontFeatures: const [FontFeature.tabularFigures()]))),
            AnimatedOpacity(duration: dur, opacity: rightAlpha, child: Text(l10n.healthBalanceSavedPct(pocketPct), style: GoogleFonts.plusJakartaSans(fontSize: 9.5, fontWeight: rightSelected ? FontWeight.w700 : FontWeight.w500, color: rightSelected ? p.textPrimary : p.textSubtle, fontFeatures: const [FontFeature.tabularFigures()]))),
          ],
        ),
        AnimatedSize(
          duration: dur,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topLeft,
          child: _selectedSide != null
              ? Padding(
                  key: ValueKey('health_balance_split_desc_$_selectedSide'),
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    leftSelected ? l10n.healthBalanceSplitLiquidDesc : l10n.healthBalanceSplitPocketDesc,
                    style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w500, color: p.textMuted),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
