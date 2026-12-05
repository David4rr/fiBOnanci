import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/storage/pocket_image_storage.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

class PocketWishImagePicker extends StatelessWidget {
  final String? imagePath;
  final ValueChanged<String?> onImageChanged;

  const PocketWishImagePicker({
    super.key,
    required this.imagePath,
    required this.onImageChanged,
  });

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    final saved = await PocketImageStorage.savePocketImage(picked.path);
    onImageChanged(saved ?? picked.path);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final hasFile = imagePath != null && File(imagePath!).existsSync();
    if (!hasFile) {
      return InkWell(
        onTap: _pickImage,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.canvasInputSearch,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.canvasBorder),
          ),
          child: Row(
            children: [
              Icon(Icons.add_photo_alternate_outlined, size: 20, color: AppColors.textAccent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.pocketWishAddPhoto,
                  style: AppTypography.listTitle.copyWith(fontSize: 13.5, color: AppColors.textWhite),
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textMuted),
            ],
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        children: [
          Image.file(
            File(imagePath!),
            height: 128,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.15),
                    Colors.black.withValues(alpha: 0.55),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _chipAction(Icons.photo_library_outlined, l10n.pocketWishChangePhoto, _pickImage),
                const SizedBox(width: 6),
                _chipAction(Icons.close_rounded, l10n.pocketWishRemovePhoto, () => onImageChanged(null)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipAction(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF0C0D11).withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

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
