import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import 'settings_style.dart';

class SettingsEncryptionSubPage extends StatelessWidget {
  const SettingsEncryptionSubPage({super.key});

  Widget _buildPoint({
    required IconData icon,
    required String title,
    required String description,
  }) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 19, color: AppColors.textAccent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: SettingsStyle.title),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    style: SettingsStyle.sub.copyWith(fontSize: 12, height: 1.45),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isEn = AppL10n.of(context).localeName.startsWith('en');
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: SettingsStyle.listPadding(context, top: 14),
      children: [
        Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.textIncome),
            ),
            const SizedBox(width: 8),
            Text(
              isEn ? 'ACTIVE • PROTECTED ALWAYS' : 'AKTIF • PERLINDUNGAN PERMANEN',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
                color: AppColors.textIncome,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          isEn
              ? 'Your financial ledger is encrypted locally on this device.'
              : 'Seluruh catatan keuangan Anda terenkripsi langsung di perangkat ini.',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textWhite,
            height: 1.35,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isEn
              ? 'Database encryption runs automatically in the background and cannot be turned off, ensuring data stays unreadable outside the app.'
              : 'Enkripsi database berjalan otomatis dan selalu aktif agar data tetap tidak dapat dibaca di luar aplikasi.',
          style: SettingsStyle.sub.copyWith(fontSize: 12.5, height: 1.5),
        ),
        const SizedBox(height: 24),
        SettingsStyle.sectionHeader(isEn ? 'SECURITY LAYERS' : 'LAPISAN PERLINDUNGAN'),
        const SizedBox(height: 6),
        _buildPoint(
          icon: Icons.enhanced_encryption_outlined,
          title: isEn ? 'AES-256 Local Storage' : 'Penyimpanan Lokal AES-256',
          description: isEn
              ? 'Accounts, transactions, subscriptions, and savings pockets are stored in an encrypted SQLCipher database.'
              : 'Rekening, transaksi, tagihan, dan kantong tabungan disimpan dalam database lokal terenkripsi (SQLCipher).',
        ),
        _buildPoint(
          icon: Icons.key_rounded,
          title: isEn ? 'Device-Managed Master Key' : 'Kunci Utama Dikelola Perangkat',
          description: isEn
              ? 'Your encryption key is sealed inside the device hardware keystore and never leaves your phone.'
              : 'Kunci enkripsi disimpan aman di dalam sistem keamanan perangkat (Keystore) dan tidak pernah dikirim keluar.',
        ),
        _buildPoint(
          icon: Icons.cloud_off_rounded,
          title: isEn ? '100% Offline & Private' : '100% Offline & Privat',
          description: isEn
              ? 'No external server or third party receives your financial history.'
              : 'Tidak ada server cloud atau pihak ketiga yang dapat mengakses riwayat finansial Anda.',
        ),
      ],
    );
  }
}
