import 'package:flutter/material.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

export 'pocket_wish_image_picker.dart';

class PocketAutoSweepToggles extends StatelessWidget {
  final bool autoSweepSurplus;
  final bool reminderEnabled;
  final ValueChanged<bool> onAutoSweepChanged;
  final ValueChanged<bool> onReminderChanged;

  const PocketAutoSweepToggles({
    super.key,
    required this.autoSweepSurplus,
    required this.reminderEnabled,
    required this.onAutoSweepChanged,
    required this.onReminderChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _toggleRow(
          title: l10n.pocketAutoSweepTitle,
          subtitle: l10n.pocketAutoSweepSub,
          value: autoSweepSurplus,
          onChanged: onAutoSweepChanged,
        ),
        const SizedBox(height: 8),
        _toggleRow(
          title: l10n.pocketReminderTitle,
          subtitle: l10n.pocketReminderSub,
          value: reminderEnabled,
          onChanged: onReminderChanged,
        ),
      ],
    );
  }

  Widget _toggleRow({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.canvasInputSearch,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.canvasBorder, width: 0.8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.listTitle.copyWith(fontSize: 13, color: AppColors.textWhite)),
                const SizedBox(height: 2),
                Text(subtitle, style: AppTypography.listSubtitle.copyWith(fontSize: 11)),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: AppColors.textAccent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
