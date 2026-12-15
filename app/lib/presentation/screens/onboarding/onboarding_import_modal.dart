import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:io';
import '../../../core/services/runtime_env.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_event.dart';
import '../../../core/security/backup_cipher.dart';
import '../../../core/storage/profile_preferences_storage.dart';
import '../../modals/settings/settings_backup_helper.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'onboarding_import_form_view.dart';
import 'onboarding_import_password_view.dart';
import 'onboarding_import_progress.dart';

class OnboardingImportModal extends StatefulWidget {
  static const int maxImportBytes = SettingsBackupHelper.maxImportBytes;
  final VoidCallback onImportSuccess;
  final String? initialJson;
  const OnboardingImportModal({super.key, required this.onImportSuccess, this.initialJson});

  static Future<void> show(BuildContext context, {required VoidCallback onImportSuccess, String? initialJson}) {
    final bloc = context.read<FinanceBloc>();
    return showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider.value(value: bloc, child: OnboardingImportModal(onImportSuccess: onImportSuccess, initialJson: initialJson)),
    );
  }

  @override
  State<OnboardingImportModal> createState() => _OnboardingImportModalState();
}

class _OnboardingImportModalState extends State<OnboardingImportModal> {
  static const _logName = 'fibonanci.backup.import';
  static const _tableKeys = ['profiles', 'categories', 'wallets', 'pockets', 'subscriptions', 'transactions', 'receivables'];

  List<File> _foundFiles = [];
  bool _isSearching = true, _isImporting = false, _isImportSuccess = false, _needsPassword = false, _isDecrypting = false;
  int _importStep = 1;
  String? _errorMessage, _passwordError;
  Map<String, dynamic>? _summaryData, _pendingEncryptedPayload;
  Timer? _autoAdvanceTimer;

  @override
  void initState() {
    super.initState();
    SettingsBackupHelper.scanBackupFiles().then((f) {
      if (mounted) setState(() { _foundFiles = f; _isSearching = false; });
    }).catchError((Object e, StackTrace st) {
      dev.log('scanBackupFiles failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      if (mounted) setState(() => _isSearching = false);
    });
    if (widget.initialJson != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _restoreJson(widget.initialJson!));
    }
  }

  @override
  void dispose() { _autoAdvanceTimer?.cancel(); super.dispose(); }

  Future<void> _pickJsonFile() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json', 'fib']);
      if (files.isEmpty) return;
      final picked = files.first;
      final raw = await SettingsBackupHelper.readValidatedBackupSource(path: picked.path, readBytes: picked.readAsBytes);
      await _restoreJson(raw);
    } on FormatException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } on Object catch (e, st) {
      dev.log('pickJsonFile failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      if (mounted) {
        setState(() => _errorMessage = e.runtimeType.toString().contains('MissingPluginException')
            ? 'Harap restart penuh aplikasi (Stop & Run) untuk memuat plugin native.'
            : 'Gagal membaca berkas cadangan. Pastikan berkas valid dan dapat diakses.');
      }
    }
  }

  Future<void> _restoreJson(String rawJson) async {
    if (!mounted) return;
    setState(() { _errorMessage = null; _needsPassword = false; });
    if (rawJson.length > OnboardingImportModal.maxImportBytes) {
      setState(() => _errorMessage = 'Ukuran berkas melebihi batas maksimum 25 MB.');
      return;
    }
    try {
      final decoded = jsonDecode(rawJson.trim());
      if (decoded is! Map<String, dynamic>) { setState(() => _errorMessage = 'Format file JSON tidak sesuai.'); return; }
      if (BackupCipher.isEncryptedPayload(decoded)) { setState(() { _pendingEncryptedPayload = decoded; _needsPassword = true; _passwordError = null; }); return; }
      if (!_tableKeys.any(decoded.containsKey)) { setState(() => _errorMessage = 'Data cadangan tidak valid (tidak ada rekening/transaksi).'); return; }
      final confirmed = await AppConfirmationDialog.show(
        context, title: 'Impor Cadangan Tanpa Enkripsi?', confirmText: 'Lanjutkan Impor', cancelText: 'Batal', confirmColor: AppColors.textAccent,
        content: 'Berkas JSON ini tidak dilindungi kata sandi. Pastikan berkas berasal dari perangkat Anda sendiri sebelum memulihkan data.',
      );
      if (confirmed != true || !mounted) return;
      await _processRestoration(decoded);
    } on FormatException {
      if (mounted) setState(() => _errorMessage = 'Format JSON cadangan rusak atau tidak valid.');
    } on Object catch (e, st) {
      dev.log('restoreJson failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      if (mounted) setState(() => _errorMessage = 'Gagal memproses berkas cadangan.');
    }
  }

  Future<void> _decryptAndRestore(String password) async {
    final payload = _pendingEncryptedPayload;
    if (payload == null || _isDecrypting) return;
    _isDecrypting = true;
    try {
      final decrypted = await SettingsBackupHelper.runBackground(() => BackupCipher.decrypt(payload, password));
      if (!mounted) return;
      setState(() { _needsPassword = false; _pendingEncryptedPayload = null; _passwordError = null; });
      await _processRestoration(decrypted);
    } on InvalidBackupPasswordException catch (e) {
      if (mounted) setState(() => _passwordError = e.message);
    } on Object catch (e, st) {
      dev.log('decryptBackup failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      if (mounted) setState(() => _passwordError = 'Gagal membuka berkas cadangan terenkripsi.');
    } finally {
      _isDecrypting = false;
    }
  }

  static int _countEntries(Map<String, dynamic> data, String listKey, String countKey) {
    final list = data[listKey];
    if (list is List) return list.length;
    final count = data[countKey];
    return count is int ? count : 0;
  }

  Future<void> _processRestoration(Map<String, dynamic> data) async {
    if (!_tableKeys.any(data.containsKey)) {
      if (mounted) setState(() => _errorMessage = 'Data cadangan tidak valid (tidak ada rekening/transaksi).');
      return;
    }
    final bloc = context.read<FinanceBloc>();
    setState(() { _isImporting = true; _importStep = 1; _isImportSuccess = false; _errorMessage = null; });
    final isTest = RuntimeEnv.isFlutterTest;
    final stepDelay = isTest ? const Duration(milliseconds: 10) : const Duration(milliseconds: 320);
    try {
      final profileMap = data['profile'];
      _summaryData = {
        'walletsCount': _countEntries(data, 'wallets', 'walletsCount'),
        'transactionsCount': _countEntries(data, 'transactions', 'transactionsCount'),
        'subscriptionsCount': _countEntries(data, 'subscriptions', 'subscriptionsCount'),
        'username': profileMap is Map ? (profileMap['username']?.toString() ?? 'User') : 'User',
      };
      await Future.delayed(stepDelay);
      if (!mounted) return;
      setState(() => _importStep = 2);
      await bloc.repository.restoreJsonBackup(data);
      bloc.add(const LoadFinanceData());
      await ProfilePreferencesStorage.setOnboardingCompleted(true);
      await Future.delayed(stepDelay);
      if (!mounted) return;
      setState(() { _importStep = 3; _isImportSuccess = true; });
      _autoAdvanceTimer = Timer(isTest ? const Duration(milliseconds: 20) : const Duration(milliseconds: 1200), () {
        if (mounted && _isImportSuccess) _finishImport();
      });
    } on FormatException catch (e, st) {
      dev.log('restoreJsonBackup format error', name: _logName, error: e, stackTrace: st);
      if (mounted) setState(() { _isImportSuccess = false; _errorMessage = e.message; });
    } on Object catch (e, st) {
      dev.log('restoreJsonBackup failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      if (mounted) setState(() { _isImportSuccess = false; _errorMessage = 'Gagal memulihkan data cadangan. Pastikan isi berkas valid.'; });
    }
  }

  void _finishImport() {
    _autoAdvanceTimer?.cancel();
    final navigator = Navigator.of(context);
    final hostContext = navigator.context;
    navigator.pop();
    if (hostContext.mounted) {
      AppSnackBar.showSuccess(hostContext, 'Data Dipulihkan', message: 'Cadangan data berhasil dipulihkan! Selamat datang.', tag: 'IMPORT');
    }
    widget.onImportSuccess();
  }

  @override
  Widget build(BuildContext context) => ModalSheetScaffold(
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: SingleChildScrollView(
            child: _needsPassword
                ? OnboardingImportPasswordView(errorMessage: _passwordError, onPasswordSubmitted: _decryptAndRestore, onCancel: () => setState(() { _needsPassword = false; _pendingEncryptedPayload = null; _passwordError = null; }))
                : _isImporting
                    ? OnboardingImportProgress(step: _importStep, isSuccess: _isImportSuccess, errorMessage: _errorMessage, summary: _summaryData, onContinue: _finishImport, onRetry: () => setState(() { _isImporting = false; _errorMessage = null; }))
                    : OnboardingImportFormView(foundFiles: _foundFiles, isSearching: _isSearching, errorMessage: _errorMessage, onPickFile: _pickJsonFile, onFileSelected: _restoreJson),
          ),
        ),
      );
}
