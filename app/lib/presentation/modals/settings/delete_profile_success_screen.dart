import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'settings_style.dart';

class DeleteProfileSuccessScreen extends StatelessWidget {
  final bool isMulti;
  final String username;

  const DeleteProfileSuccessScreen({
    super.key,
    required this.isMulti,
    required this.username,
  });

  @override
  Widget build(BuildContext context) {
    final title = isMulti ? 'Profil Berhasil Dihapus' : 'Profil Berhasil Direset';
    final subtitle = isMulti
        ? 'Profil @$username dan seluruh datanya telah dihapus bersih dari perangkat.'
        : 'Seluruh data profil @$username telah dikembalikan ke kondisi awal.';
    final statusLabel = isMulti ? 'Terhapus Permanen' : 'Direset ke Awal';

    return Scaffold(
      backgroundColor: AppColors.canvasBg,
      body: Stack(
        children: [
          Positioned(
            top: -120,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 340,
                height: 340,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.neoCoral.withValues(alpha: 0.22),
                      AppColors.neoCoral.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: IPhoneViewportContainer(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                child: Column(
                  children: [
                    const Spacer(),
                    Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.neoCoral.withValues(alpha: 0.16),
                        border: Border.all(
                          color: AppColors.neoCoral.withValues(alpha: 0.6),
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: AppColors.neoCoral,
                        size: 46,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textWhite,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      style: SettingsStyle.sub.copyWith(fontSize: 13.5, height: 1.45),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.canvasCardSurface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Column(
                        children: [
                          _InfoRow(label: 'Profil', value: '@$username'),
                          Divider(height: 22, color: AppColors.dividerSubtle),
                          _InfoRow(label: 'Status', value: statusLabel, highlight: true),
                        ],
                      ),
                    ),
                    const Spacer(),
                    PrimaryActionButton(
                      key: const Key('settings_delete_profile_done_btn'),
                      text: 'Selesai',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _InfoRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: SettingsStyle.sub.copyWith(fontSize: 13)),
        Text(
          value,
          style: SettingsStyle.title.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: highlight ? AppColors.neoCoral : AppColors.textWhite,
          ),
        ),
      ],
    );
  }
}
