import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/storage/pocket_image_storage.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/common/common_widgets.dart';

class PocketWishImagePicker extends StatefulWidget {
  final String profileId;
  final String? imagePath;
  final ValueChanged<String?> onImageChanged;

  const PocketWishImagePicker({
    super.key,
    required this.profileId,
    required this.imagePath,
    required this.onImageChanged,
  });

  @override
  State<PocketWishImagePicker> createState() => _PocketWishImagePickerState();
}

class _PocketWishImagePickerState extends State<PocketWishImagePicker> {
  bool _fileExists = false;

  @override
  void initState() {
    super.initState();
    _checkFileExists(widget.imagePath);
  }

  @override
  void didUpdateWidget(covariant PocketWishImagePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath) {
      _checkFileExists(widget.imagePath);
    }
  }

  Future<void> _checkFileExists(String? path) async {
    if (path == null || path.isEmpty) {
      if (_fileExists && mounted) setState(() => _fileExists = false);
      return;
    }
    final exists = await File(path).exists();
    if (mounted && widget.imagePath == path && _fileExists != exists) {
      setState(() => _fileExists = exists);
    }
  }

  Future<void> _pickImage(BuildContext context) async {
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      final saved = await PocketImageStorage.savePocketImage(picked.path, profileId: widget.profileId);
      if (saved != null) widget.onImageChanged(saved);
    } on Object catch (e) {
      dev.log('Pick pocket image failed: ${e.runtimeType}', name: 'fibonanci.pocket.image_picker');
      if (context.mounted) {
        AppSnackBar.showError(
          context,
          AppL10n.of(context).pocketWishAddPhoto,
          message: 'Gagal memuat foto. Coba pilih gambar lain.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final path = widget.imagePath;
    if (path == null || path.isEmpty || !_fileExists) {
      return _buildEmptyPicker(context);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        children: [
          Image.file(
            File(path),
            height: 128,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _buildEmptyPicker(context),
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
                _chipAction(Icons.photo_library_outlined, l10n.pocketWishChangePhoto, () => _pickImage(context)),
                const SizedBox(width: 6),
                _chipAction(Icons.close_rounded, l10n.pocketWishRemovePhoto, () => widget.onImageChanged(null)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPicker(BuildContext context) {
    final l10n = AppL10n.of(context);
    return InkWell(
      onTap: () => _pickImage(context),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.canvasInputSearch,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.canvasBorder),
        ),
        child: Row(children: [
          Icon(Icons.add_photo_alternate_outlined, size: 20, color: AppColors.textAccent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.pocketWishAddPhoto,
              style: AppTypography.listTitle.copyWith(fontSize: 13.5, color: AppColors.textWhite),
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textMuted),
        ]),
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
