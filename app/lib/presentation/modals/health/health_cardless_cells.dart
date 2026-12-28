import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../domain/services/financial_health_service.dart';
import 'health_audit_animations.dart';
import 'health_audit_painters.dart';
import 'health_audit_palette.dart';

class HealthCommitmentDialCell extends StatelessWidget {
  final HealthPillarMetric metric;
  final String title, note;
  final Color fillColor, textColor;
  final HealthAuditPalette palette;

  const HealthCommitmentDialCell({super.key, required this.metric, required this.title, required this.note, required this.fillColor, required this.textColor, required this.palette});

  @override
  Widget build(BuildContext context) {
    final ratio = (parseLeadingHealthNumber(metric.displayValue) / 100.0).clamp(0.0, 0.50);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        SizedBox(
          height: 62,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: ratio),
                duration: healthAnimDuration(context, const Duration(milliseconds: 680)),
                curve: Curves.easeOutCubic,
                builder: (_, animatedRatio, _) => CustomPaint(
                  size: const Size(double.infinity, 62),
                  painter: HealthBillQuotaPainter(
                    ratioFraction: animatedRatio,
                    trackColor: palette.track,
                    fillColor: fillColor,
                    tickColor: palette.textPrimary,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(metric.displayValue, style: GoogleFonts.plusJakartaSans(fontSize: 22, fontWeight: FontWeight.w800, color: textColor, letterSpacing: -0.6, fontFeatures: const [FontFeature.tabularFigures()])),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        HealthPairFooter(title: title, note: note, palette: palette),
      ],
    );
  }
}

class HealthSavingsSteppedCell extends StatelessWidget {
  final HealthPillarMetric metric;
  final String title, note, minLabel;
  final Color fillColor, textColor;
  final HealthAuditPalette palette;

  const HealthSavingsSteppedCell({super.key, required this.metric, required this.title, required this.note, required this.minLabel, required this.fillColor, required this.textColor, required this.palette});

  @override
  Widget build(BuildContext context) {
    final pct = (parseLeadingHealthNumber(metric.displayValue) / 100.0).clamp(0.0, 0.35);
    final actualH = (48.0 * (pct / 0.35)).clamp(10.0, 48.0);
    final minY = 48.0 * (0.20 / 0.35);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        SizedBox(
          height: 62,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(metric.displayValue, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 24, fontWeight: FontWeight.w800, color: textColor, letterSpacing: -0.8, fontFeatures: const [FontFeature.tabularFigures()])),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 66,
                height: 60,
                child: Stack(
                  alignment: Alignment.bottomLeft,
                  children: [
                    Positioned(bottom: minY, left: 0, right: 0, child: Container(height: 1, color: palette.textSubtle.withValues(alpha: 0.45))),
                    Positioned(bottom: minY + 3, left: 0, child: Text(minLabel, style: GoogleFonts.plusJakartaSans(fontSize: 8.5, fontWeight: FontWeight.w600, color: palette.textSubtle))),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0.0, end: 1.0),
                      duration: healthAnimDuration(context, const Duration(milliseconds: 660)),
                      curve: Curves.easeOutCubic,
                      builder: (_, t, _) => Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(width: 13, height: 11 * t, decoration: BoxDecoration(color: palette.track, borderRadius: BorderRadius.circular(4))),
                          const SizedBox(width: 5),
                          Container(width: 13, height: 18 * Curves.easeOutCubic.transform(((t - 0.12) / 0.88).clamp(0.0, 1.0)), decoration: BoxDecoration(color: palette.track, borderRadius: BorderRadius.circular(4))),
                          const SizedBox(width: 5),
                          Container(width: 14, height: actualH * Curves.easeOutCubic.transform(((t - 0.22) / 0.78).clamp(0.0, 1.0)), decoration: BoxDecoration(color: fillColor, borderRadius: BorderRadius.circular(4))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        HealthPairFooter(title: title, note: note, palette: palette),
      ],
    );
  }
}

class HealthCompactMiniCell extends StatelessWidget {
  final HealthPillarMetric metric;
  final String title;
  final Color fillColor, textColor;
  final HealthAuditPalette palette;

  const HealthCompactMiniCell({super.key, required this.metric, required this.title, required this.fillColor, required this.textColor, required this.palette});

  @override
  Widget build(BuildContext context) {
    final ratio = (metric.score.isFinite ? metric.score / 100.0 : 0.0).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(metric.displayValue, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 22, fontWeight: FontWeight.w800, color: textColor, letterSpacing: -0.6, fontFeatures: const [FontFeature.tabularFigures()])),
        const SizedBox(height: 10),
        HealthAnimatedBar(
          ratio: ratio,
          height: 6,
          borderRadius: 3,
          minVisibleRatio: 0.06,
          trackColor: palette.track,
          fillColor: fillColor,
          duration: const Duration(milliseconds: 580),
        ),
        const SizedBox(height: 14),
        HealthPairFooter(title: title, note: metric.benchmark, palette: palette),
      ],
    );
  }
}

class HealthPairFooter extends StatelessWidget {
  final String title, note;
  final HealthAuditPalette palette;

  const HealthPairFooter({super.key, required this.title, required this.note, required this.palette});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w700, color: palette.textPrimary)),
            Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w400, color: palette.textSubtle)),
          ],
        ),
      ),
      Icon(Icons.chevron_right_rounded, size: 16, color: palette.textSubtle),
    ],
  );
}
