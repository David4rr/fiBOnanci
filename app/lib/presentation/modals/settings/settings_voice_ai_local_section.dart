import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/smart_input/local_llm_model_manager.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'settings_style.dart';

class SettingsVoiceAiLocalSection extends StatefulWidget {
  final String modelPath;
  final ValueChanged<String> onModelPathChanged;

  const SettingsVoiceAiLocalSection({
    super.key,
    required this.modelPath,
    required this.onModelPathChanged,
  });

  @override
  State<SettingsVoiceAiLocalSection> createState() => _SettingsVoiceAiLocalSectionState();
}

class _SettingsVoiceAiLocalSectionState extends State<SettingsVoiceAiLocalSection> {
  late final TextEditingController _urlCtrl;
  String _selectedPresetId = LocalLlmModelManager.presets.first.id;
  bool _downloading = false;
  bool _cancelled = false;
  double _progress = 0.0;
  String _progressLabel = '';

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: LocalLlmModelManager.presets.first.defaultUrl);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _startDownload() async {
    final l10n = AppL10n.of(context);
    final preset = LocalLlmModelManager.presets.firstWhere((e) => e.id == _selectedPresetId);
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) return;

    setState(() {
      _downloading = true;
      _cancelled = false;
      _progress = 0.0;
      _progressLabel = l10n.settingsVoiceAiConnecting;
    });

    final savedPath = await LocalLlmModelManager.downloadModel(
      url: url,
      fileName: preset.fileName,
      isCancelled: () => _cancelled,
      onProgress: (prog, recv, total) {
        if (!mounted) return;
        final recvMb = (recv / (1024 * 1024)).toStringAsFixed(1);
        final totalMb = total > 0 ? '${(total / (1024 * 1024)).toStringAsFixed(0)} MB' : '?';
        setState(() {
          _progress = prog;
          _progressLabel = '$recvMb / $totalMb';
        });
      },
    );

    if (!mounted) return;
    setState(() => _downloading = false);
    if (savedPath != null) {
      widget.onModelPathChanged(savedPath);
      AppSnackBar.showSuccess(context, l10n.settingsVoiceAiDownloadDoneTitle, message: l10n.settingsVoiceAiDownloadDoneMsg(preset.name));
    } else if (!_cancelled) {
      AppSnackBar.showWarning(context, l10n.settingsVoiceAiDownloadErrTitle, message: l10n.settingsVoiceAiDownloadErrMsg);
    }
  }

  Future<void> _pickLocalFile() async {
    final l10n = AppL10n.of(context);
    final files = await FilePicker.pickFiles(type: FileType.any);
    final path = files.firstOrNull?.path;
    if (path == null) return;
    final imported = await LocalLlmModelManager.importLocalFile(path);
    if (!mounted || imported == null) return;
    widget.onModelPathChanged(imported);
    AppSnackBar.showSuccess(context, l10n.settingsVoiceAiImportedTitle, message: p.basename(imported));
  }

  Future<void> _deleteCurrentModel() async {
    await LocalLlmModelManager.deleteModel(widget.modelPath);
    widget.onModelPathChanged('');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final hasFile = widget.modelPath.isNotEmpty && File(widget.modelPath).existsSync();
    final sizeMb = hasFile ? (File(widget.modelPath).lengthSync() / (1024 * 1024)).toStringAsFixed(1) : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.canvasInputSearch, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.canvasBorder)),
          child: Row(
            children: [
              Icon(hasFile ? Icons.check_circle_rounded : Icons.memory_rounded, size: 20, color: hasFile ? AppColors.textIncome : AppColors.textMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(hasFile ? p.basename(widget.modelPath) : l10n.settingsVoiceAiNoModel, style: SettingsStyle.title.copyWith(fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(hasFile ? l10n.settingsVoiceAiModelReadySub(sizeMb!) : l10n.settingsVoiceAiModelEmptySub, style: SettingsStyle.sub.copyWith(fontSize: 11)),
                  ],
                ),
              ),
              if (hasFile) IconButton(icon: Icon(Icons.delete_outline_rounded, color: AppColors.neoCoral, size: 20), onPressed: _deleteCurrentModel),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(l10n.settingsVoiceAiPresetHeader, style: SettingsStyle.sub.copyWith(fontSize: 12)),
        const SizedBox(height: 6),
        ...LocalLlmModelManager.presets.map((preset) {
          final selected = preset.id == _selectedPresetId;
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: InkWell(
              onTap: _downloading ? null : () => setState(() { _selectedPresetId = preset.id; _urlCtrl.text = preset.defaultUrl; }),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? AppColors.textAccent.withValues(alpha: 0.12) : AppColors.canvasInputSearch,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: selected ? AppColors.textAccent : AppColors.canvasBorder),
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(preset.name, style: SettingsStyle.title.copyWith(fontSize: 12.5))),
                    Text(preset.sizeLabel, style: SettingsStyle.sub.copyWith(fontSize: 11.5)),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        TextField(
          controller: _urlCtrl,
          style: SettingsStyle.sub.copyWith(fontSize: 11.5, color: AppColors.textWhite),
          decoration: InputDecoration(
            labelText: l10n.settingsVoiceAiUrlLabel,
            labelStyle: SettingsStyle.sub.copyWith(fontSize: 11.5),
            filled: true,
            fillColor: AppColors.canvasInputSearch,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.canvasBorder)),
          ),
        ),
        const SizedBox(height: 12),
        if (_downloading) ...[
          LinearProgressIndicator(value: _progress > 0 ? _progress : null, color: AppColors.textAccent),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_progressLabel, style: SettingsStyle.sub.copyWith(fontSize: 11.5)),
              TextButton(onPressed: () => setState(() => _cancelled = true), child: Text(l10n.settingsVoiceAiCancelBtn, style: TextStyle(color: AppColors.neoCoral))),
            ],
          ),
        ] else
          Row(
            children: [
              Expanded(child: PrimaryActionButton(text: l10n.settingsVoiceAiDownloadBtn, onPressed: _startDownload)),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _pickLocalFile,
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52), side: BorderSide(color: AppColors.canvasBorder), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                child: Text(l10n.settingsVoiceAiPickFileBtn, style: SettingsStyle.title.copyWith(fontSize: 12.5)),
              ),
            ],
          ),
      ],
    );
  }
}
