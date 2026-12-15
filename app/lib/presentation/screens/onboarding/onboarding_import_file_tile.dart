import 'dart:developer' as dev;
import 'dart:io';
import 'package:flutter/material.dart';
import '../../modals/settings/settings_backup_helper.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';

class OnboardingImportFileTile extends StatelessWidget {
  static const _logName = 'fibonanci.backup.import_tile';
  final File file;
  final ValueChanged<String> onSelected;

  const OnboardingImportFileTile({
    super.key,
    required this.file,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final fileName = file.path.split(Platform.pathSeparator).last;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.canvasBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.canvasBorder),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: const Icon(Icons.description_outlined, color: AppColors.neoChartreuse, size: 24),
        title: Text(fileName, style: TextStyle(color: AppColors.textWhite, fontSize: 13, fontWeight: FontWeight.w600)),
        subtitle: Text('Ketuk untuk pulihkan', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
        trailing: Icon(Icons.arrow_forward_ios_rounded, color: AppColors.textMuted, size: 14),
        onTap: () async {
          try {
            final content = await SettingsBackupHelper.readValidatedBackupSource(
              path: file.path,
              readBytes: file.readAsBytes,
            );
            if (!context.mounted) return;
            onSelected(content);
          } on FormatException catch (e) {
            if (context.mounted) {
              AppSnackBar.showError(context, 'Gagal Membaca File', message: e.message, tag: 'IMPORT');
            }
          } on Object catch (e, st) {
            dev.log('readBackupTile failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
            if (context.mounted) {
              AppSnackBar.showError(
                context,
                'Gagal Membaca File',
                message: 'Berkas cadangan tidak dapat dibaca atau tidak valid.',
                tag: 'IMPORT',
              );
            }
          }
        },
      ),
    );
  }
}
