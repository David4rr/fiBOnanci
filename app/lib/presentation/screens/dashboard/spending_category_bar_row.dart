import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Compact interactive category bar row inside the dark obsidian Spending card.
class SpendingCategoryBarRow extends StatelessWidget {
  final String label, amountText;
  final double fraction;
  final Color color;
  final bool isSelected, dimmed;
  final VoidCallback onTap;

  const SpendingCategoryBarRow({
    super.key,
    required this.label,
    required this.amountText,
    required this.fraction,
    required this.color,
    required this.isSelected,
    required this.dimmed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: dimmed ? 0.36 : 1.0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 9.5,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                      color: Colors.white.withValues(alpha: isSelected ? 0.96 : 0.72),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  amountText,
                  maxLines: 1,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: isSelected ? 0.96 : 0.62),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2.5),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: isSelected ? 5 : 3.5,
                width: double.infinity,
                child: ColoredBox(
                  color: Colors.white.withValues(alpha: 0.11),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: fraction,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999)),
                    ),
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
