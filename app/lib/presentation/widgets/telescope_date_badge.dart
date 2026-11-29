import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import 'common/animated_counting_text.dart';

/// Calm borderless date pill mirroring the ruler's vertical accent bar,
/// with smooth tabular counting animation for day transitions.
class TelescopeDateBadge extends StatelessWidget {
  final String label;
  final Color accent;
  final bool isHighlighted;
  final VoidCallback? onTap;

  static final RegExp _dayPattern = RegExp(r'\d+');

  const TelescopeDateBadge({
    super.key,
    required this.label,
    required this.accent,
    required this.isHighlighted,
    this.onTap,
  });

  Widget _buildLabelText(TextStyle style) {
    final match = _dayPattern.firstMatch(label);
    if (match == null) {
      return Text(label, style: style);
    }
    final prefix = label.substring(0, match.start);
    final dayValue = double.tryParse(match.group(0)!) ?? 1.0;
    final suffix = label.substring(match.end);

    return AnimatedCountingText(
      value: dayValue,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      animateOnMount: false,
      respectPrivacyMask: false,
      style: style,
      formatter: (v) => '$prefix${v.round()}$suffix',
    );
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = GoogleFonts.plusJakartaSans(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: AppColors.textWhite,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isHighlighted
              ? AppColors.canvasCardSurface
              : AppColors.canvasInputSearch,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 2.5,
              height: 10,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 7),
            _buildLabelText(textStyle),
            if (onTap != null) ...[
              const SizedBox(width: 3),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 14,
                color: AppColors.textMuted.withValues(alpha: 0.8),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
