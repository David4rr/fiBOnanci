import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/native_bridge/security_bridge.dart';
import '../../../core/storage/voice_ai_settings_storage.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'settings_style.dart';
import 'settings_voice_ai_local_section.dart';

class SettingsVoiceAiSubPage extends StatefulWidget {
  const SettingsVoiceAiSubPage({super.key});

  @override
  State<SettingsVoiceAiSubPage> createState() => _SettingsVoiceAiSubPageState();
}

class _SettingsVoiceAiSubPageState extends State<SettingsVoiceAiSubPage> {
  late bool _enabled;
  late String _mode;
  late String _localModelPath;
  late final TextEditingController _apiKeyCtrl;
  bool _obscureKey = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _enabled = VoiceAiSettingsStorage.isEnabled;
    _mode = VoiceAiSettingsStorage.mode;
    _localModelPath = VoiceAiSettingsStorage.localModelPath;
    _apiKeyCtrl = TextEditingController(text: VoiceAiSettingsStorage.apiKey);
  }

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    super.dispose();
  }

  Future<bool> _persist({required bool enabled, required String mode, String? apiKey, String? localModelPath}) async {
    try {
      await VoiceAiSettingsStorage.save(enabled: enabled, mode: mode, apiKey: apiKey, localModelPath: localModelPath);
      return true;
    } on SecurityVaultException catch (e, st) {
      dev.log('Voice AI vault error: ${e.code}', name: 'fibonanci.ui.voice_ai', error: e, stackTrace: st);
    } on Object catch (e, st) {
      dev.log('Voice AI save failed: ${e.runtimeType}', name: 'fibonanci.ui.voice_ai', error: e, stackTrace: st);
    }
    if (mounted) {
      final isEn = AppL10n.of(context).localeName.startsWith('en');
      AppSnackBar.showWarning(
        context,
        isEn ? 'Unable to save settings' : 'Gagal menyimpan pengaturan',
        message: isEn ? 'Secure storage or model path validation failed.' : 'Penyimpanan terenkripsi atau validasi model gagal.',
      );
    }
    return false;
  }

  Future<void> _saveConfig() async {
    final l10n = AppL10n.of(context);
    final key = _apiKeyCtrl.text.trim();
    if (_enabled && _mode == 'api' && key.isEmpty) {
      AppSnackBar.showWarning(context, l10n.settingsVoiceAiErrKeyTitle, message: l10n.settingsVoiceAiErrKeyMsg);
      return;
    }
    if (_enabled && _mode == 'local' && (_localModelPath.isEmpty || !await File(_localModelPath).exists())) {
      if (!mounted) return;
      AppSnackBar.showWarning(context, l10n.settingsVoiceAiErrModelTitle, message: l10n.settingsVoiceAiErrModelMsg);
      return;
    }
    if (!mounted) return;
    setState(() => _saving = true);
    final saved = await _persist(enabled: _enabled, mode: _mode, apiKey: key, localModelPath: _localModelPath);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) return;
    AppSnackBar.showSuccess(
      context,
      _enabled ? l10n.settingsVoiceAiSavedActive : l10n.settingsVoiceAiSavedOff,
      message: _enabled
          ? (_mode == 'local' ? l10n.settingsVoiceAiSavedLocalMsg : l10n.settingsVoiceAiSavedApiMsg)
          : l10n.settingsVoiceAiSavedOffMsg,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 48),
      children: [
        SettingsStyle.switchRow(
          switchKey: const Key('settings_voice_ai_switch'),
          title: l10n.settingsVoiceAiEnable,
          value: _enabled,
          onChanged: (v) async {
            setState(() => _enabled = v);
            if (!v) await _persist(enabled: false, mode: _mode);
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _modeChip('local', l10n.settingsVoiceAiModeLocal),
            const SizedBox(width: 8),
            _modeChip('api', l10n.settingsVoiceAiModeApi),
          ],
        ),
        const SizedBox(height: 16),
        if (_mode == 'local')
          SettingsVoiceAiLocalSection(
            modelPath: _localModelPath,
            onModelPathChanged: (path) async {
              final nextEnabled = path.isNotEmpty ? true : _enabled;
              final saved = await _persist(enabled: nextEnabled, mode: 'local', localModelPath: path);
              if (saved && mounted) setState(() { _localModelPath = path; _enabled = nextEnabled; });
            },
          )
        else ...[
          Text(l10n.settingsVoiceAiApiKeyLabel, style: SettingsStyle.sub.copyWith(fontSize: 12)),
          const SizedBox(height: 6),
          TextField(
            key: const Key('settings_voice_ai_key_field'),
            controller: _apiKeyCtrl,
            obscureText: _obscureKey,
            style: SettingsStyle.title.copyWith(fontSize: 13.5),
            decoration: InputDecoration(
              hintText: 'AIza...',
              hintStyle: SettingsStyle.sub,
              filled: true,
              fillColor: AppColors.canvasInputSearch,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.canvasBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.canvasBorder)),
              suffixIcon: IconButton(
                icon: Icon(_obscureKey ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18, color: AppColors.textMuted),
                onPressed: () => setState(() => _obscureKey = !_obscureKey),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        PrimaryActionButton(
          text: _saving ? l10n.settingsVoiceAiSaving : l10n.settingsVoiceAiSaveBtn,
          isLoading: _saving,
          onPressed: _saveConfig,
        ),
        const SizedBox(height: 12),
        Text(
          l10n.settingsVoiceAiHint,
          style: SettingsStyle.sub.copyWith(fontSize: 11.5, height: 1.45),
        ),
      ],
    );
  }

  Widget _modeChip(String mode, String label) {
    final active = _mode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _mode = mode),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: active ? AppColors.textAccent : AppColors.canvasInputSearch,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: active ? AppColors.textAccent : AppColors.canvasBorder),
          ),
          child: Center(
            child: Text(
              label,
              style: SettingsStyle.title.copyWith(
                fontSize: 12.5,
                color: active ? AppColors.textDarkPrimary : AppColors.textWhite,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
