import 'dart:developer' as dev;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../widgets/common/common_widgets.dart';
import 'profile_settings_tab.dart';
import 'settings_backup_helper.dart';

class SettingsExportSubPage extends StatefulWidget {
  final FinanceState state;
  const SettingsExportSubPage({super.key, required this.state});

  static final _unsafeFileCharsRx = RegExp(r'[^a-z0-9_-]');
  static final _formulaLeadRx = RegExp(r'^[=+\-@\t\r]');
  static final _illegalXmlCtrlRx = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]');

  static String _neutralizeFormula(String raw) {
    final trimmed = raw.trimLeft();
    if (_formulaLeadRx.hasMatch(raw) || _formulaLeadRx.hasMatch(trimmed)) {
      return "'$raw";
    }
    return raw;
  }

  static String formatCsvCell(String raw) {
    final singleLine = raw.replaceAll('\r', ' ').replaceAll('\n', ' ');
    final neutralized = _neutralizeFormula(singleLine);
    return '"${neutralized.replaceAll('"', '""')}"';
  }

  static String formatXmlCell(String raw) {
    final cleaned = _neutralizeFormula(raw.replaceAll(_illegalXmlCtrlRx, ''));
    return cleaned
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  @override
  State<SettingsExportSubPage> createState() => _SettingsExportSubPageState();
}

class _SettingsExportSubPageState extends State<SettingsExportSubPage> {
  static const _logName = 'fibonanci.export.spreadsheet';
  String? _savedPath;
  bool _isExporting = false;

  Future<List<TransactionEntry>> _loadAllTransactions(FinanceState s) async {
    final rows = await context.read<FinanceBloc>().repository.getTransactions(
          profileId: s.profile.id,
          limit: null,
        );
    return rows.where((t) => !t.isDeleted && t.amount.isFinite).toList();
  }

  Future<void> _export({required bool asExcel}) async {
    if (_isExporting) return;
    _isExporting = true;
    try {
      final s = widget.state;
      final txs = await _loadAllTransactions(s);
      final wMap = {for (final w in s.wallets) w.id: w.name};
      final cMap = {for (final c in s.categories) c.id: c.name};
      final rawSlug = s.profile.username.toLowerCase().replaceAll(SettingsExportSubPage._unsafeFileCharsRx, '_');
      final u = rawSlug.isNotEmpty ? rawSlug : 'profile';
      final String path;
      if (!asExcel) {
        final b = StringBuffer('\uFEFFTanggal,Tipe,Rekening,Kategori,Nominal (IDR),Catatan\n');
        for (final t in txs) {
          final d = t.transactionDate.toLocal().toIso8601String().split('T').first;
          b.writeln(
            '$d,${SettingsExportSubPage.formatCsvCell(t.type)},'
            '${SettingsExportSubPage.formatCsvCell(wMap[t.walletId] ?? '-')},'
            '${SettingsExportSubPage.formatCsvCell(cMap[t.categoryId] ?? '-')},'
            '${t.amount.toStringAsFixed(0)},'
            '${SettingsExportSubPage.formatCsvCell(t.notes ?? '')}',
          );
        }
        path = await SettingsBackupHelper.saveExportFile('fibonanci_transaksi_$u.csv', b.toString());
      } else {
        final b = StringBuffer(
          '<?xml version="1.0"?><?mso-application progid="Excel.Sheet"?>'
          '<Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet" xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet">'
          '<Worksheet ss:Name="Transaksi"><Table>'
          '<Row><Cell><Data ss:Type="String">Tanggal</Data></Cell><Cell><Data ss:Type="String">Tipe</Data></Cell>'
          '<Cell><Data ss:Type="String">Rekening</Data></Cell><Cell><Data ss:Type="String">Kategori</Data></Cell>'
          '<Cell><Data ss:Type="String">Nominal (IDR)</Data></Cell><Cell><Data ss:Type="String">Catatan</Data></Cell></Row>',
        );
        for (final t in txs) {
          final d = t.transactionDate.toLocal().toIso8601String().split('T').first;
          b.write(
            '<Row><Cell><Data ss:Type="String">$d</Data></Cell>'
            '<Cell><Data ss:Type="String">${SettingsExportSubPage.formatXmlCell(t.type)}</Data></Cell>'
            '<Cell><Data ss:Type="String">${SettingsExportSubPage.formatXmlCell(wMap[t.walletId] ?? '-')}</Data></Cell>'
            '<Cell><Data ss:Type="String">${SettingsExportSubPage.formatXmlCell(cMap[t.categoryId] ?? '-')}</Data></Cell>'
            '<Cell><Data ss:Type="Number">${t.amount.toStringAsFixed(0)}</Data></Cell>'
            '<Cell><Data ss:Type="String">${SettingsExportSubPage.formatXmlCell(t.notes ?? '')}</Data></Cell></Row>',
          );
        }
        b.write('</Table></Worksheet></Workbook>');
        path = await SettingsBackupHelper.saveExportFile('fibonanci_transaksi_$u.xls', b.toString());
      }
      if (mounted) setState(() => _savedPath = path);
    } on Object catch (e, st) {
      dev.log('Spreadsheet export failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      if (mounted) {
        AppSnackBar.showWarning(context, 'Ekspor Gagal', message: 'Tidak dapat menulis berkas ke penyimpanan perangkat.');
      }
    } finally {
      _isExporting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return ListView(padding: const EdgeInsets.fromLTRB(24, 12, 24, 48), children: [
      SettingsStyle.sectionHeader(l10n.exportFormatHeader),
      const SizedBox(height: 6),
      SettingsStyle.optionRow(
        key: const Key('settings_export_csv_file_btn'),
        title: l10n.exportCsvTitle,
        subtitle: l10n.exportCsvSub,
        selected: _savedPath?.endsWith('.csv') ?? false,
        onTap: () => _export(asExcel: false),
      ),
      SettingsStyle.optionRow(
        key: const Key('settings_export_excel_file_btn'),
        title: l10n.exportExcelTitle,
        subtitle: l10n.exportExcelSub,
        selected: _savedPath?.endsWith('.xls') ?? false,
        onTap: () => _export(asExcel: true),
      ),
      if (_savedPath != null) ...[
        const SizedBox(height: 16),
        Text(
          l10n.exportSavedTo(_savedPath!.split('/').last.split('\\').last),
          key: const Key('settings_export_saved_path'),
          style: SettingsStyle.accent,
        ),
      ],
    ]);
  }
}
