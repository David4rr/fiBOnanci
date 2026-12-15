import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

class SmartVoiceChipOption {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const SmartVoiceChipOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });
}

/// Minimalist borderless tonal chip strip used inline inside the Voice sheet.
class SmartVoiceChipStrip extends StatelessWidget {
  final List<SmartVoiceChipOption> options;

  const SmartVoiceChipStrip({super.key, required this.options});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                options[i].onTap();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: options[i].selected
                      ? AppColors.neoChartreuse.withValues(alpha: 0.16)
                      : AppColors.canvasInputSearch,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  options[i].label,
                  style: AppTypography.listSubtitle.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: options[i].selected ? AppColors.textAccent : AppColors.textWhite,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
