import 'dart:developer' as dev;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';

class BackupExportCompletedView extends StatelessWidget {
  static const _logName = 'fibonanci.backup.share';

  final FinanceState state;
  final String savedPath;
  final bool isEncrypted;
  final int? walletsCount;
  final int? transactionsCount;
  final int? subscriptionsCount;

  const BackupExportCompletedView({
    super.key,
    required this.state,
    required this.savedPath,
    this.isEncrypted = false,
    this.walletsCount,
    this.transactionsCount,
    this.subscriptionsCount,
  });

  Widget _buildStatChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.canvasBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.canvasBorder),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: AppColors.neoChartreuse, size: 14),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(color: AppColors.textWhite, fontSize: 11, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  Future<void> _shareFile(BuildContext context) async {
    final trimmed = savedPath.trim();
    if (trimmed.isEmpty || trimmed == '-') return;
    if (trimmed.startsWith('content://')) {
      AppSnackBar.showSuccess(
        context,
        'Berkas Sudah Tersimpan',
        message: 'Buka Pengelola File atau aplikasi Drive di lokasi yang baru kamu pilih untuk membagikan berkas.',
      );
      return;
    }
    try {
      final file = File(trimmed);
      if (!await file.exists()) {
        if (context.mounted) {
          AppSnackBar.showWarning(context, 'Berkas Tidak Ditemukan', message: 'Berkas cadangan sudah dipindahkan atau dihapus.');
        }
        return;
      }
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: 'Cadangan Data fiBOnanci'),
      );
    } on Object catch (e, st) {
      dev.log('Share backup failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      if (context.mounted) {
        AppSnackBar.showWarning(context, 'Gagal Membagikan', message: 'Tidak dapat membuka dialog bagikan berkas.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final wCount = walletsCount ?? state.wallets.length;
    final tCount = transactionsCount ?? state.totalTransactionCount;
    final sCount = subscriptionsCount ?? state.subscriptions.length;
    final isContentUri = savedPath.startsWith('content://');
    final fileName = isContentUri
        ? Uri.decodeComponent(savedPath.split('%2F').last.split('/').last)
        : savedPath.split(Platform.pathSeparator).last;
    final friendlyLocation = isContentUri
        ? 'Folder pilihan kamu di Pengelola File / Drive'
        : (Platform.isIOS
            ? 'Aplikasi Files > Di iPhone Saya > Fibonanci App'
            : 'Pengelola File > Folder Download / Documents');

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: AppColors.neoMint.withValues(alpha: 0.12), shape: BoxShape.circle),
          child: const Icon(Icons.check_circle_rounded, color: AppColors.neoMint, size: 36),
        ),
        const SizedBox(height: 10),
        Text('Cadangan Berhasil Disimpan!', style: TextStyle(color: AppColors.textWhite, fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isEncrypted) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: AppColors.textIncome.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
                child: Row(children: [
                  Icon(Icons.lock_rounded, color: AppColors.textIncome, size: 12),
                  const SizedBox(width: 4),
                  Text('Terenkripsi', style: TextStyle(color: AppColors.textIncome, fontSize: 11, fontWeight: FontWeight.bold)),
                ]),
              ),
              const SizedBox(width: 6),
            ],
            Text('Aman & Offline', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.folder_outlined, color: AppColors.textAccent, size: 16),
              const SizedBox(width: 6),
              Text('LOKASI PENYIMPANAN:', style: TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
            ]),
            const SizedBox(height: 8),
            Text(fileName, style: TextStyle(color: AppColors.textAccent, fontSize: 12.5, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(friendlyLocation, style: TextStyle(color: AppColors.textMuted, fontSize: 11.5, height: 1.35)),
          ]),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
          _buildStatChip(Icons.account_balance_wallet_outlined, '$wCount Rekening'),
          _buildStatChip(Icons.receipt_long_outlined, '$tCount Transaksi'),
          if (sCount > 0) _buildStatChip(Icons.subscriptions_outlined, '$sCount Tagihan'),
        ]),
        const SizedBox(height: 16),
        PrimaryActionButton(
          key: const Key('export_finish_btn'),
          text: 'Selesai',
          icon: Icons.check_circle_rounded,
          onPressed: () => Navigator.pop(context),
        ),
        const SizedBox(height: 10),
        Center(
          child: TextButton.icon(
            key: const Key('export_share_btn'),
            icon: Icon(Icons.folder_shared_outlined, color: AppColors.textAccent, size: 16),
            label: Text('Pilih Lokasi Lain / Bagikan Berkas', style: TextStyle(color: AppColors.textAccent, fontSize: 12.5, fontWeight: FontWeight.w600)),
            onPressed: () => _shareFile(context),
          ),
        ),
      ],
    );
  }
}
