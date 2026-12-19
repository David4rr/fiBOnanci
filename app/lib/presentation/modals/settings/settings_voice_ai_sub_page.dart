import 'dart:async';
import 'dart:developer' as dev;

import 'package:flutter/material.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/native_bridge/security_bridge.dart';
import '../../../core/smart_input/ai_provider_catalog.dart';
import '../../../core/storage/voice_ai_settings_storage.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'settings_style.dart';

class SettingsVoiceAiSubPage extends StatefulWidget {
  const SettingsVoiceAiSubPage({super.key});

  @override
  State<SettingsVoiceAiSubPage> createState() => _SettingsVoiceAiSubPageState();
}

class _SettingsVoiceAiSubPageState extends State<SettingsVoiceAiSubPage> {
  late bool _enabled;
  late String _provider;
  late final TextEditingController _apiKeyCtrl, _modelCtrl, _endpointCtrl;
  Timer? _debounce;
  bool _obscureKey = true, _saving = false;

  AiProviderPreset get _preset => AiProviderCatalog.byId(_provider);

  @override
  void initState() {
    super.initState();
    _enabled = VoiceAiSettingsStorage.isEnabled;
    _provider = VoiceAiSettingsStorage.provider;
    _apiKeyCtrl = TextEditingController(text: VoiceAiSettingsStorage.apiKey);
    _modelCtrl = TextEditingController(text: VoiceAiSettingsStorage.model.isNotEmpty ? VoiceAiSettingsStorage.model : _preset.defaultModel);
    _endpointCtrl = TextEditingController(text: VoiceAiSettingsStorage.customEndpoint);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _apiKeyCtrl.dispose();
    _modelCtrl.dispose();
    _endpointCtrl.dispose();
    super.dispose();
  }

  String _effectiveModel(String id, String raw) => raw.trim().isNotEmpty ? raw.trim() : AiProviderCatalog.byId(id).defaultModel;

  String? _validationError(AppLocalizations l10n, String id, String key, String model, String endpoint) {
    if (key.trim().isEmpty) return l10n.settingsVoiceAiErrKeyEmpty;
    if (!AiProviderCatalog.isValidModel(_effectiveModel(id, model))) return l10n.settingsVoiceAiErrModelInvalid;
    if (AiProviderCatalog.byId(id).requiresCustomEndpoint && AiProviderCatalog.validateCustomEndpointSyntax(endpoint) == null) {
      return l10n.settingsVoiceAiErrEndpointInvalid;
    }
    return null;
  }

  Future<bool> _persist({required bool enabled, required String provider, required String apiKey, required String model, required String endpoint}) async {
    if (mounted) setState(() => _saving = true);
    var ok = false;
    try {
      await VoiceAiSettingsStorage.save(enabled: enabled, provider: provider, apiKey: apiKey, model: model, customEndpoint: endpoint);
      ok = true;
    } on SecurityVaultException catch (e, st) {
      dev.log('Voice AI vault error: ${e.code}', name: 'fibonanci.ui.voice_ai', error: e, stackTrace: st);
    } on Object catch (e, st) {
      dev.log('Voice AI save failed: ${e.runtimeType}', name: 'fibonanci.ui.voice_ai', error: e, stackTrace: st);
    }
    if (mounted) {
      setState(() => _saving = false);
      if (!ok) {
        final l10n = AppL10n.of(context);
        AppSnackBar.showWarning(context, l10n.settingsVoiceAiSaveErrTitle, message: l10n.settingsVoiceAiSaveErrMsg);
      }
    }
    return ok;
  }

  Future<void> _handleToggle(bool next) async {
    _debounce?.cancel();
    final l10n = AppL10n.of(context);
    final key = _apiKeyCtrl.text.trim(), model = _modelCtrl.text.trim(), endpoint = _endpointCtrl.text.trim();
    if (next) {
      final err = _validationError(l10n, _provider, key, model, endpoint);
      if (err != null) { AppSnackBar.showWarning(context, l10n.settingsVoiceAiErrKeyTitle, message: err); return; }
    }
    if (await _persist(enabled: next, provider: _provider, apiKey: key, model: model, endpoint: endpoint) && mounted) {
      setState(() => _enabled = next);
    }
  }

  Future<void> _handleProviderChanged(String? nextId) async {
    if (nextId == null || nextId == _provider) return;
    _debounce?.cancel();
    final l10n = AppL10n.of(context);
    final nextModel = AiProviderCatalog.byId(nextId).defaultModel;
    final key = _apiKeyCtrl.text.trim(), endpoint = _endpointCtrl.text.trim();
    final keepEnabled = _enabled && _validationError(l10n, nextId, key, nextModel, endpoint) == null;
    if (!await _persist(enabled: keepEnabled, provider: nextId, apiKey: key, model: nextModel, endpoint: endpoint) || !mounted) return;
    setState(() { _provider = nextId; _modelCtrl.text = nextModel; _enabled = keepEnabled; });
  }

  void _scheduleSave() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      if (!mounted) return;
      final l10n = AppL10n.of(context);
      final key = _apiKeyCtrl.text.trim(), model = _modelCtrl.text.trim(), endpoint = _endpointCtrl.text.trim();
      final nextEnabled = _enabled && _validationError(l10n, _provider, key, model, endpoint) == null;
      final safeModel = (model.isEmpty || AiProviderCatalog.isValidModel(model)) ? model : VoiceAiSettingsStorage.model;
      final safeEndpoint = (!_preset.requiresCustomEndpoint || endpoint.isEmpty || AiProviderCatalog.validateCustomEndpointSyntax(endpoint) != null) ? endpoint : VoiceAiSettingsStorage.customEndpoint;
      if (await _persist(enabled: nextEnabled, provider: _provider, apiKey: key, model: safeModel, endpoint: safeEndpoint) && mounted && nextEnabled != _enabled) {
        setState(() => _enabled = nextEnabled);
      }
    });
  }

  InputDecoration _inputDeco(String hint, {Widget? suffix}) => InputDecoration(
        hintText: hint, hintStyle: SettingsStyle.sub, filled: true, fillColor: AppColors.canvasInputSearch,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.canvasBorder)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.canvasBorder)),
        suffixIcon: suffix,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final preset = _preset;
    final endpointBad = preset.requiresCustomEndpoint && _endpointCtrl.text.trim().isNotEmpty && AiProviderCatalog.validateCustomEndpointSyntax(_endpointCtrl.text) == null;
    final modelBad = _modelCtrl.text.trim().isNotEmpty && !AiProviderCatalog.isValidModel(_modelCtrl.text);
    final statusText = _saving
        ? l10n.settingsVoiceAiSavingAuto
        : (_enabled ? l10n.settingsVoiceAiStatusActive(preset.displayName) : l10n.settingsVoiceAiStatusInactive);

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 48),
      children: [
        SettingsStyle.switchRow(switchKey: const Key('settings_voice_ai_switch'), title: l10n.settingsVoiceAiEnable, value: _enabled, onChanged: _handleToggle),
        const SizedBox(height: 14),
        Text(l10n.settingsVoiceAiProviderLabel, style: SettingsStyle.sub.copyWith(fontSize: 12)),
        const SizedBox(height: 6),
        AppDropdownField<String>(
          key: const Key('settings_voice_ai_provider_field'), value: _provider,
          hintText: l10n.settingsVoiceAiProviderHint, onChanged: _handleProviderChanged,
          options: AiProviderCatalog.presets.map((p) => AppDropdownOption<String>(value: p.id, label: p.displayName, accentColor: AppColors.textAccent, leading: const Icon(Icons.auto_awesome_outlined, size: 17))).toList(),
        ),
        const SizedBox(height: 14),
        Text(l10n.settingsVoiceAiProviderApiKeyLabel(preset.displayName), style: SettingsStyle.sub.copyWith(fontSize: 12)),
        const SizedBox(height: 6),
        TextField(
          key: const Key('settings_voice_ai_key_field'), controller: _apiKeyCtrl, obscureText: _obscureKey,
          onChanged: (_) => _scheduleSave(), style: SettingsStyle.title.copyWith(fontSize: 13.5),
          decoration: _inputDeco(preset.keyHint, suffix: IconButton(icon: Icon(_obscureKey ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18, color: AppColors.textMuted), onPressed: () => setState(() => _obscureKey = !_obscureKey))),
        ),
        if (preset.requiresCustomEndpoint) ...[
          const SizedBox(height: 14),
          Text(l10n.settingsVoiceAiEndpointLabel, style: SettingsStyle.sub.copyWith(fontSize: 12)),
          const SizedBox(height: 6),
          TextField(
            key: const Key('settings_voice_ai_endpoint_field'), controller: _endpointCtrl, keyboardType: TextInputType.url,
            onChanged: (_) { setState(() {}); _scheduleSave(); }, style: SettingsStyle.title.copyWith(fontSize: 13),
            decoration: _inputDeco('https://api.example.com/v1/chat/completions'),
          ),
          if (endpointBad) Padding(padding: const EdgeInsets.only(top: 4), child: Text(l10n.settingsVoiceAiEndpointBad, style: const TextStyle(fontSize: 11, color: AppColors.neoCoral))),
        ],
        const SizedBox(height: 14),
        Text(l10n.settingsVoiceAiModelLabel, style: SettingsStyle.sub.copyWith(fontSize: 12)),
        const SizedBox(height: 6),
        TextField(
          key: const Key('settings_voice_ai_model_field'), controller: _modelCtrl,
          onChanged: (_) { setState(() {}); _scheduleSave(); }, style: SettingsStyle.title.copyWith(fontSize: 13),
          decoration: _inputDeco(preset.defaultModel.isNotEmpty ? preset.defaultModel : 'gpt-6-luna'),
        ),
        if (modelBad) Padding(padding: const EdgeInsets.only(top: 4), child: Text(l10n.settingsVoiceAiModelBad, style: const TextStyle(fontSize: 11, color: AppColors.neoCoral))),
        const SizedBox(height: 14),
        Row(children: [
          if (_saving) SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.6, color: AppColors.textAccent))
          else Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: _enabled ? AppColors.textIncome : AppColors.textSubtle)),
          const SizedBox(width: 8),
          Expanded(child: Text(statusText, style: SettingsStyle.sub.copyWith(fontSize: 11.5, color: _enabled ? AppColors.textIncome : AppColors.textMuted))),
        ]),
        const SizedBox(height: 10),
        Text(l10n.settingsVoiceAiHint, style: SettingsStyle.sub.copyWith(fontSize: 11.5, height: 1.45)),
      ],
    );
  }
}
