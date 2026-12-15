import 'dart:async';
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
  Timer? _keyDebounce;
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
    _keyDebounce?.cancel();
    _apiKeyCtrl.dispose();
    super.dispose();
  }

  Future<bool> _persist({required bool enabled, required String mode, String? apiKey, String? localModelPath}) async {
    if (mounted) setState(() => _saving = true);
    var ok = false;
    try {
      await VoiceAiSettingsStorage.save(enabled: enabled, mode: mode, apiKey: apiKey, localModelPath: localModelPath);
      ok = true;
    } on SecurityVaultException catch (e, st) {
      dev.log('Voice AI vault error: ${e.code}', name: 'fibonanci.ui.voice_ai', error: e, stackTrace: st);
    } on Object catch (e, st) {
      dev.log('Voice AI save failed: ${e.runtimeType}', name: 'fibonanci.ui.voice_ai', error: e, stackTrace: st);
    }
    if (mounted) {
      setState(() => _saving = false);
      if (!ok) {
        final isEn = AppL10n.of(context).localeName.startsWith('en');
        AppSnackBar.showWarning(context, isEn ? 'Unable to save settings' : 'Gagal menyimpan pengaturan',
            message: isEn ? 'Secure storage or model path validation failed.' : 'Penyimpanan terenkripsi atau validasi model gagal.');
      }
    }
    return ok;
  }

  Future<bool> _isModeReady(String mode, {String? keyOverride, String? modelOverride}) async {
    if (mode == 'api') return (keyOverride ?? _apiKeyCtrl.text).trim().isNotEmpty;
    final path = (modelOverride ?? _localModelPath).trim();
    if (path.isEmpty) return false;
    return File(path).exists();
  }

  Future<void> _handleToggle(bool next) async {
    _keyDebounce?.cancel();
    final l10n = AppL10n.of(context);
    if (!next) {
      final saved = await _persist(enabled: false, mode: _mode, apiKey: _apiKeyCtrl.text.trim(), localModelPath: _localModelPath);
      if (saved && mounted) setState(() => _enabled = false);
      return;
    }
    final ready = await _isModeReady(_mode);
    if (!mounted) return;
    if (!ready) {
      AppSnackBar.showWarning(context, _mode == 'api' ? l10n.settingsVoiceAiErrKeyTitle : l10n.settingsVoiceAiErrModelTitle,
          message: _mode == 'api' ? l10n.settingsVoiceAiErrKeyMsg : l10n.settingsVoiceAiErrModelMsg);
      return;
    }
    final saved = await _persist(enabled: true, mode: _mode, apiKey: _apiKeyCtrl.text.trim(), localModelPath: _localModelPath);
    if (saved && mounted) setState(() => _enabled = true);
  }

  Future<void> _handleModeChanged(String nextMode) async {
    if (nextMode == _mode) return;
    _keyDebounce?.cancel();
    final ready = await _isModeReady(nextMode);
    if (!mounted) return;
    final keepEnabled = _enabled && ready;
    final saved = await _persist(enabled: keepEnabled, mode: nextMode, apiKey: _apiKeyCtrl.text.trim(), localModelPath: _localModelPath);
    if (!saved || !mounted) return;
    final dropped = _enabled && !keepEnabled;
    setState(() { _mode = nextMode; _enabled = keepEnabled; });
    if (dropped) {
      final l10n = AppL10n.of(context);
      AppSnackBar.showWarning(context, nextMode == 'api' ? l10n.settingsVoiceAiErrKeyTitle : l10n.settingsVoiceAiErrModelTitle,
          message: nextMode == 'api' ? l10n.settingsVoiceAiErrKeyMsg : l10n.settingsVoiceAiErrModelMsg);
    }
  }

  void _handleApiKeyChanged(String raw) {
    _keyDebounce?.cancel();
    _keyDebounce = Timer(const Duration(milliseconds: 450), () async {
      if (!mounted) return;
      final key = raw.trim();
      final nextEnabled = (_mode == 'api' && key.isEmpty) ? false : _enabled;
      final saved = await _persist(enabled: nextEnabled, mode: _mode, apiKey: key, localModelPath: _localModelPath);
      if (saved && mounted && nextEnabled != _enabled) setState(() => _enabled = nextEnabled);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isEn = l10n.localeName.startsWith('en');
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 48),
      children: [
        SettingsStyle.switchRow(switchKey: const Key('settings_voice_ai_switch'), title: l10n.settingsVoiceAiEnable, value: _enabled, onChanged: _handleToggle),
        const SizedBox(height: 12),
        Row(children: [_modeChip('local', l10n.settingsVoiceAiModeLocal), const SizedBox(width: 8), _modeChip('api', l10n.settingsVoiceAiModeApi)]),
        const SizedBox(height: 16),
        if (_mode == 'local')
          SettingsVoiceAiLocalSection(
            modelPath: _localModelPath,
            onModelPathChanged: (path) async {
              final nextEnabled = path.isNotEmpty ? true : false;
              final saved = await _persist(enabled: nextEnabled, mode: 'local', localModelPath: path);
              if (saved && mounted) setState(() { _localModelPath = path; _enabled = nextEnabled; });
            },
          )
        else ...[
          Text(l10n.settingsVoiceAiApiKeyLabel, style: SettingsStyle.sub.copyWith(fontSize: 12)),
          const SizedBox(height: 6),
          TextField(
            key: const Key('settings_voice_ai_key_field'), controller: _apiKeyCtrl, obscureText: _obscureKey, onChanged: _handleApiKeyChanged,
            style: SettingsStyle.title.copyWith(fontSize: 13.5),
            decoration: InputDecoration(
              hintText: 'AIza...', hintStyle: SettingsStyle.sub, filled: true, fillColor: AppColors.canvasInputSearch,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.canvasBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.canvasBorder)),
              suffixIcon: IconButton(icon: Icon(_obscureKey ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18, color: AppColors.textMuted), onPressed: () => setState(() => _obscureKey = !_obscureKey)),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(children: [
          if (_saving)
            SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.6, color: AppColors.textAccent))
          else
            Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: _enabled ? AppColors.textIncome : AppColors.textSubtle)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _saving
                  ? (isEn ? 'Saving automatically...' : 'Menyimpan otomatis...')
                  : (_enabled ? (isEn ? 'Active • Changes save automatically' : 'Aktif • Perubahan tersimpan otomatis') : (isEn ? 'Inactive • Changes save automatically' : 'Nonaktif • Perubahan tersimpan otomatis')),
              style: SettingsStyle.sub.copyWith(fontSize: 11.5, color: _enabled ? AppColors.textIncome : AppColors.textMuted),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Text(l10n.settingsVoiceAiHint, style: SettingsStyle.sub.copyWith(fontSize: 11.5, height: 1.45)),
      ],
    );
  }

  Widget _modeChip(String mode, String label) {
    final active = _mode == mode;
    return Expanded(
      child: GestureDetector(
        key: Key('settings_voice_ai_mode_$mode'),
        onTap: () => _handleModeChanged(mode),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(color: active ? AppColors.textAccent : AppColors.canvasInputSearch, borderRadius: BorderRadius.circular(12), border: Border.all(color: active ? AppColors.textAccent : AppColors.canvasBorder)),
          child: Center(child: Text(label, style: SettingsStyle.title.copyWith(fontSize: 12.5, color: active ? AppColors.textDarkPrimary : AppColors.textWhite, fontWeight: active ? FontWeight.w800 : FontWeight.w600))),
        ),
      ),
    );
  }
}
