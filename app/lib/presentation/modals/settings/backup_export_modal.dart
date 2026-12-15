import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import '../../../core/services/runtime_env.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../../core/security/backup_cipher.dart';
import '../../../data/repositories/finance_repository.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'backup_export_completed_view.dart';
import 'settings_backup_helper.dart';
import 'settings_backup_saver.dart';

class BackupExportModal extends StatefulWidget {
  final FinanceState state;
  final String? password;
  final FinanceRepository? repository;

  const BackupExportModal({super.key, required this.state, this.password, this.repository});

  static Future<void> show(
    BuildContext context, {
    required FinanceState state,
    String? password,
    FinanceRepository? repository,
  }) {
    final repo = repository ?? context.read<FinanceBloc>().repository;
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BackupExportModal(state: state, password: password, repository: repo),
    );
  }

  @override
  State<BackupExportModal> createState() => _BackupExportModalState();
}

class _BackupExportModalState extends State<BackupExportModal> {
  static const _logName = 'fibonanci.backup.export';
  static final _unsafeSlugRx = RegExp(r'[^a-z0-9_-]');

  int _step = 1, _walletsCount = 0, _transactionsCount = 0, _subscriptionsCount = 0;
  bool _isComplete = false;
  String? _savedPath, _errorMessage;

  @override
  void initState() {
    super.initState();
    _walletsCount = widget.state.wallets.length;
    _transactionsCount = widget.state.totalTransactionCount;
    _subscriptionsCount = widget.state.subscriptions.length;
    _startExport();
  }

  Future<void> _startExport() async {
    final s = widget.state;
    final repo = widget.repository ?? context.read<FinanceBloc>().repository;
    final isTest = RuntimeEnv.isFlutterTest;
    final stepDelay = isTest ? const Duration(milliseconds: 10) : const Duration(milliseconds: 320);

    try {
      await Future.delayed(stepDelay);
      if (!mounted) return;

      final payload = await repo.exportFullJsonBackup(activeProfile: s.activeProfile);
      if (!mounted) return;
      _walletsCount = (payload['walletsCount'] as int?) ?? 0;
      _transactionsCount = (payload['transactionsCount'] as int?) ?? 0;
      _subscriptionsCount = (payload['subscriptionsCount'] as int?) ?? 0;

      setState(() => _step = 2);
      await Future.delayed(stepDelay);
      if (!mounted) return;

      final password = widget.password;
      final jsonStr = await SettingsBackupHelper.runBackground(() {
        final finalPayload = (password != null && password.isNotEmpty)
            ? BackupCipher.encrypt(payload, password)
            : payload;
        return const JsonEncoder.withIndent('  ').convert(finalPayload);
      });

      if (!mounted) return;
      setState(() => _step = 3);
      await Future.delayed(stepDelay);
      if (!mounted) return;

      final rawSlug = s.profile.username.toLowerCase().replaceAll(_unsafeSlugRx, '_');
      final slug = rawSlug.isNotEmpty ? rawSlug : 'profile';
      final path = await SettingsBackupHelper.saveExportFile('fibonanci_backup_$slug.json', jsonStr);

      if (mounted) setState(() { _savedPath = path; _isComplete = true; });
    } on BackupExportCancelledException {
      if (mounted) setState(() => _errorMessage = 'Penyimpanan cadangan dibatalkan.');
    } on Object catch (e, st) {
      dev.log('Backup export failed at step $_step: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      if (mounted) setState(() => _errorMessage = SettingsBackupSaver.sanitizeErrorDetail(e, _step));
    }
  }

  Widget _buildStepItem(int stepNumber, String title, String subtitle) {
    final isDone = _step > stepNumber || _isComplete;
    final isCurrent = _step == stepNumber && !_isComplete;
    final iconColor = isDone ? AppColors.textIncome : (isCurrent ? AppColors.textAccent : AppColors.textSubtle);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
              border: Border.all(color: iconColor.withValues(alpha: 0.5)),
            ),
            child: Center(
              child: isDone
                  ? Icon(Icons.check_rounded, color: AppColors.textIncome, size: 15)
                  : (isCurrent
                      ? SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.textAccent))
                      : Text('$stepNumber', style: TextStyle(color: AppColors.textSubtle, fontSize: 10, fontWeight: FontWeight.bold))),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(color: isDone || isCurrent ? AppColors.textWhite : AppColors.textMuted, fontSize: 13, fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600)),
              Text(subtitle, style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
            ]),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final isEnc = widget.password != null && widget.password!.isNotEmpty;

    return ModalSheetScaffold(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(child: ModalGrabHandle()),
            const SizedBox(height: 16),
            if (_errorMessage != null) ...[
              const Icon(Icons.error_outline_rounded, color: AppColors.neoCoral, size: 40),
              const SizedBox(height: 8),
              Text(_errorMessage!, style: const TextStyle(color: AppColors.neoCoral, fontSize: 12)),
              const SizedBox(height: 16),
              PrimaryActionButton(text: 'Tutup', onPressed: () => Navigator.pop(context)),
            ] else if (!_isComplete) ...[
              ModalHeader(
                title: isEnc ? 'Menyimpan Cadangan Terenkripsi' : 'Menyimpan Cadangan JSON',
                subtitle: isEnc ? 'Mengamankan data dengan kata sandi...' : 'Memproses data keuangan ke berkas offline.',
              ),
              const SizedBox(height: 14),
              _buildStepItem(1, 'Mengumpulkan Data Akun', '$_walletsCount Rekening • $_transactionsCount Transaksi • $_subscriptionsCount Tagihan'),
              _buildStepItem(2, isEnc ? 'Mengamankan Cadangan' : 'Mengemas Berkas Cadangan', isEnc ? 'Mengunci data agar hanya bisa dibuka dengan sandi Anda' : 'Menyiapkan berkas cadangan offline tanpa menyalin ke clipboard'),
              _buildStepItem(3, 'Menulis Berkas Penyimpanan', 'Pilih folder tujuan penyimpanan di perangkat Anda'),
            ] else
              BackupExportCompletedView(
                state: s,
                savedPath: _savedPath ?? '-',
                isEncrypted: isEnc,
                walletsCount: _walletsCount,
                transactionsCount: _transactionsCount,
                subscriptionsCount: _subscriptionsCount,
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
