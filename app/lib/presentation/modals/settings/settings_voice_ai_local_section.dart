import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/smart_input/local_llm_compatibility.dart';
import '../../../core/smart_input/local_llm_model_manager.dart';
import '../../../core/storage/voice_ai_settings_storage.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'settings_style.dart';
import 'settings_voice_ai_compat_banner.dart';

class SettingsVoiceAiLocalSection extends StatefulWidget {
  final String modelPath;
  final ValueChanged<String> onModelPathChanged;

  const SettingsVoiceAiLocalSection({super.key, required this.modelPath, required this.onModelPathChanged});

  @override
  State<SettingsVoiceAiLocalSection> createState() => _SettingsVoiceAiLocalSectionState();
}

class _SettingsVoiceAiLocalSectionState extends State<SettingsVoiceAiLocalSection> {
  static String? _cachedSizePath, _cachedSizeMb;
  late final TextEditingController _urlCtrl;
  String _selectedPresetId = LocalLlmModelManager.presets.first.id;
  bool _downloading = false, _cancelled = false, _hasFile = false, _showAdvancedUrl = false;
  double _progress = 0.0;
  String _progressLabel = '';
  DeviceLlmSpecs? _specs;
  String? _sizeMb;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: LocalLlmModelManager.presets.first.defaultUrl);
    _specs = LocalLlmCompatibility.instantSpecs;
    _hasFile = widget.modelPath.isNotEmpty && widget.modelPath == VoiceAiSettingsStorage.localModelPath && VoiceAiSettingsStorage.localModelExists;
    _sizeMb = _hasFile && _cachedSizePath == widget.modelPath ? _cachedSizeMb : null;
    if (_specs != null && widget.modelPath.isEmpty) _applyRecommendedPreset(_specs!);
    _refreshFileInfo();
    _loadSpecsAfterTransition();
  }

  @override
  void didUpdateWidget(covariant SettingsVoiceAiLocalSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.modelPath != widget.modelPath) _refreshFileInfo();
  }

  Future<void> _refreshFileInfo() async {
    final path = widget.modelPath;
    if (path.isEmpty) {
      if (mounted && (_hasFile || _sizeMb != null)) setState(() { _hasFile = false; _sizeMb = null; });
      return;
    }
    final f = File(path), exists = await f.exists();
    final size = exists ? (await f.length() / (1024 * 1024)).toStringAsFixed(1) : null;
    if (exists) { _cachedSizePath = path; _cachedSizeMb = size; }
    if (mounted && (_hasFile != exists || _sizeMb != size)) setState(() { _hasFile = exists; _sizeMb = size; });
  }

  void _applyRecommendedPreset(DeviceLlmSpecs specs) {
    final recId = specs.totalRamMb >= 5500 ? 'qwen25_15b' : 'qwen25_05b';
    final recPreset = LocalLlmModelManager.presets.firstWhere((e) => e.id == recId);
    _selectedPresetId = recPreset.id;
    _urlCtrl.text = recPreset.defaultUrl;
  }

  Future<void> _loadSpecsAfterTransition() async {
    if (_specs == null) await Future<void>.delayed(SmoothPageView.defaultDuration);
    if (!mounted) return;
    final specs = await LocalLlmCompatibility.fetchDeviceSpecs();
    if (!mounted || specs == null) return;
    final prev = _specs;
    final same = prev != null && prev.abi == specs.abi && prev.is64Bit == specs.is64Bit && prev.totalRamMb == specs.totalRamMb && prev.freeStorageMb == specs.freeStorageMb;
    if (!same) setState(() { _specs = specs; if (widget.modelPath.isEmpty) _applyRecommendedPreset(specs); });
  }

  @override
  void dispose() { _urlCtrl.dispose(); super.dispose(); }

  Future<void> _startDownload() async {
    final l10n = AppL10n.of(context);
    final preset = LocalLlmModelManager.presets.firstWhere((e) => e.id == _selectedPresetId);
    if (_specs != null) {
      final rec = LocalLlmCompatibility.evaluatePreset(preset: preset, specs: _specs!);
      if (!rec.enoughStorage || !_specs!.is64Bit) {
        AppSnackBar.showWarning(context, rec.badgeText, message: rec.reason);
        return;
      }
    }
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) return;

    setState(() { _downloading = true; _cancelled = false; _progress = 0.0; _progressLabel = l10n.settingsVoiceAiConnecting; });

    final savedPath = await LocalLlmModelManager.downloadModel(
      url: url, fileName: preset.fileName, expectedSha256: url == preset.defaultUrl ? preset.expectedSha256 : null, isCancelled: () => _cancelled,
      onProgress: (prog, recv, total) {
        if (!mounted) return;
        final recvMb = (recv / (1024 * 1024)).toStringAsFixed(1);
        final totalMb = total > 0 ? '${(total / (1024 * 1024)).toStringAsFixed(0)} MB' : '?';
        setState(() { _progress = prog; _progressLabel = '$recvMb / $totalMb'; });
      },
    );

    if (!mounted) return;
    setState(() => _downloading = false);
    if (savedPath != null) {
      widget.onModelPathChanged(savedPath);
      AppSnackBar.showSuccess(context, l10n.settingsVoiceAiDownloadDoneTitle, message: l10n.settingsVoiceAiDownloadDoneMsg(preset.name));
    } else if (!_cancelled) {
      AppSnackBar.showWarning(context, l10n.settingsVoiceAiDownloadErrTitle, message: LocalLlmModelManager.lastDownloadError ?? l10n.settingsVoiceAiDownloadErrMsg);
    }
  }

  Future<void> _pickLocalFile() async {
    final l10n = AppL10n.of(context);
    final files = await FilePicker.pickFiles(type: FileType.any);
    final path = files.firstOrNull?.path;
    if (path == null) return;
    final imported = await LocalLlmModelManager.importLocalFile(path);
    if (!mounted) return;
    if (imported == null) {
      AppSnackBar.showWarning(context, l10n.settingsVoiceAiDownloadErrTitle, message: LocalLlmModelManager.lastDownloadError ?? l10n.settingsVoiceAiDownloadErrMsg);
      return;
    }
    widget.onModelPathChanged(imported);
    AppSnackBar.showSuccess(context, l10n.settingsVoiceAiImportedTitle, message: p.basename(imported));
  }

  Future<void> _deleteCurrentModel() async { await LocalLlmModelManager.deleteModel(widget.modelPath); widget.onModelPathChanged(''); }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LlmInstalledModelCard(modelPath: widget.modelPath, hasFile: _hasFile, sizeMb: _sizeMb, onDelete: _deleteCurrentModel),
        if (_specs != null) Padding(padding: const EdgeInsets.only(top: 12), child: SettingsVoiceAiCompatBanner(specs: _specs!)),
        const SizedBox(height: 14),
        Text(l10n.settingsVoiceAiPresetHeader, style: SettingsStyle.sub.copyWith(fontSize: 12)),
        const SizedBox(height: 6),
        ...LocalLlmModelManager.presets.map((preset) => LlmPresetOptionCard(
              preset: preset,
              selected: preset.id == _selectedPresetId,
              rec: _specs == null ? null : LocalLlmCompatibility.evaluatePreset(preset: preset, specs: _specs!),
              onTap: _downloading ? null : () => setState(() { _selectedPresetId = preset.id; _urlCtrl.text = preset.defaultUrl; }),
            )),
        const SizedBox(height: 6),
        GestureDetector(
          key: const Key('voice_ai_advanced_url_toggle'), behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _showAdvancedUrl = !_showAdvancedUrl),
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [
            Text(l10n.localeName.startsWith('en') ? 'Custom download URL' : 'URL unduhan kustom', style: SettingsStyle.sub.copyWith(fontSize: 11.5)),
            const SizedBox(width: 4),
            Icon(_showAdvancedUrl ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 16, color: AppColors.textMuted),
          ])),
        ),
        if (_showAdvancedUrl)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: TextField(
              key: const Key('voice_ai_custom_url_field'), controller: _urlCtrl,
              style: SettingsStyle.sub.copyWith(fontSize: 11.5, color: AppColors.textWhite),
              decoration: InputDecoration(
                labelText: l10n.settingsVoiceAiUrlLabel, labelStyle: SettingsStyle.sub.copyWith(fontSize: 11.5),
                filled: true, fillColor: AppColors.canvasInputSearch,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ),
        const SizedBox(height: 12),
        if (_downloading) ...[
          LinearProgressIndicator(value: _progress > 0 ? _progress : null, color: AppColors.textAccent),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(_progressLabel, style: SettingsStyle.sub.copyWith(fontSize: 11.5)),
            TextButton(onPressed: () => setState(() => _cancelled = true), child: Text(l10n.settingsVoiceAiCancelBtn, style: TextStyle(color: AppColors.neoCoral))),
          ]),
        ] else
          Row(children: [
            Expanded(child: PrimaryActionButton(text: l10n.settingsVoiceAiDownloadBtn, onPressed: _startDownload)),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: _pickLocalFile,
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52), side: BorderSide(color: AppColors.canvasBorder), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              child: Text(l10n.settingsVoiceAiPickFileBtn, style: SettingsStyle.title.copyWith(fontSize: 12.5)),
            ),
          ]),
      ]);
  }
}
