import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/smart_input/ai_provider_catalog.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'ai_model_picker_field.dart';
import 'settings_style.dart';
import 'settings_voice_ai_controller.dart';

class SettingsVoiceAiSubPage extends StatefulWidget {
  const SettingsVoiceAiSubPage({super.key});

  @override
  State<SettingsVoiceAiSubPage> createState() => _SettingsVoiceAiSubPageState();
}

class _SettingsVoiceAiSubPageState extends State<SettingsVoiceAiSubPage> {
  late final SettingsVoiceAiController _ctrl;
  bool _obscureKey = true;

  @override
  void initState() {
    super.initState();
    _ctrl = SettingsVoiceAiController(onSaveError: _showSaveError);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _showSaveError() {
    if (!mounted) return;
    final l10n = AppL10n.of(context);
    AppSnackBar.showWarning(context, l10n.settingsVoiceAiSaveErrTitle, message: l10n.settingsVoiceAiSaveErrMsg);
  }

  InputDecoration _inputDeco(String hint, {Widget? suffix}) => InputDecoration(
        hintText: hint,
        hintStyle: SettingsStyle.sub,
        filled: true,
        fillColor: AppColors.canvasInputSearch,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.canvasBorder)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.canvasBorder)),
        suffixIcon: suffix,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return ListenableBuilder(
      listenable: _ctrl,
      builder: (context, _) {
        final preset = _ctrl.preset;
        final endpointTrim = _ctrl.endpointCtrl.text.trim();
        final endpointBad = preset.requiresCustomEndpoint && endpointTrim.isNotEmpty && AiProviderCatalog.validateCustomEndpointSyntax(endpointTrim) == null;
        final needsEndpoint = preset.requiresCustomEndpoint && AiProviderCatalog.validateCustomEndpointSyntax(endpointTrim) == null;
        final statusText = _ctrl.saving
            ? l10n.settingsVoiceAiSavingAuto
            : (_ctrl.enabled ? l10n.settingsVoiceAiStatusActive(preset.displayName) : l10n.settingsVoiceAiStatusInactive);

        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: SettingsStyle.listPadding(context, top: 16),
          children: [
            SettingsStyle.switchRow(
              switchKey: const Key('settings_voice_ai_switch'),
              title: l10n.settingsVoiceAiEnable,
              value: _ctrl.enabled,
              onChanged: (next) async {
                final err = await _ctrl.handleToggle(next, l10n);
                if (err != null && context.mounted) {
                  AppSnackBar.showWarning(context, l10n.settingsVoiceAiErrKeyTitle, message: err);
                }
              },
            ),
            const SizedBox(height: 14),
            Text(l10n.settingsVoiceAiProviderLabel, style: SettingsStyle.sub.copyWith(fontSize: 12)),
            const SizedBox(height: 6),
            AppDropdownField<String>(
              key: const Key('settings_voice_ai_provider_field'),
              value: _ctrl.provider,
              hintText: l10n.settingsVoiceAiProviderHint,
              onChanged: (nextId) => unawaited(_ctrl.handleProviderChanged(nextId, l10n)),
              options: AiProviderCatalog.presets
                  .map((p) => AppDropdownOption<String>(
                        value: p.id,
                        label: p.displayName,
                        accentColor: AppColors.textAccent,
                        leading: const Icon(Icons.auto_awesome_outlined, size: 17),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 14),
            Text(l10n.settingsVoiceAiProviderApiKeyLabel(preset.displayName), style: SettingsStyle.sub.copyWith(fontSize: 12)),
            const SizedBox(height: 6),
            TextField(
              key: const Key('settings_voice_ai_key_field'),
              controller: _ctrl.apiKeyCtrl,
              obscureText: _obscureKey,
              onChanged: (_) => _ctrl.onCredentialEdited(l10n),
              style: SettingsStyle.title.copyWith(fontSize: 13.5),
              decoration: _inputDeco(
                preset.keyHint,
                suffix: IconButton(
                  icon: Icon(_obscureKey ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18, color: AppColors.textMuted),
                  onPressed: () => setState(() => _obscureKey = !_obscureKey),
                ),
              ),
            ),
            if (preset.requiresCustomEndpoint) ...[
              const SizedBox(height: 14),
              Text(l10n.settingsVoiceAiEndpointLabel, style: SettingsStyle.sub.copyWith(fontSize: 12)),
              const SizedBox(height: 6),
              TextField(
                key: const Key('settings_voice_ai_endpoint_field'),
                controller: _ctrl.endpointCtrl,
                keyboardType: TextInputType.url,
                onChanged: (_) => _ctrl.onCredentialEdited(l10n),
                style: SettingsStyle.title.copyWith(fontSize: 13),
                decoration: _inputDeco('https://api.example.com/v1/chat/completions'),
              ),
              if (endpointBad)
                Padding(padding: const EdgeInsets.only(top: 4), child: Text(l10n.settingsVoiceAiEndpointBad, style: const TextStyle(fontSize: 11, color: AppColors.neoCoral))),
            ],
            const SizedBox(height: 14),
            AiModelPickerField(
              models: _ctrl.detectedModels,
              selectedModel: _ctrl.selectedModel,
              loading: _ctrl.loadingModels,
              hasApiKey: _ctrl.apiKeyCtrl.text.trim().isNotEmpty,
              needsValidEndpoint: needsEndpoint,
              manualMode: _ctrl.manualMode,
              manualModelInvalid: _ctrl.manualModelCtrl.text.trim().isNotEmpty && !AiProviderCatalog.isValidModel(_ctrl.manualModelCtrl.text),
              errorCode: _ctrl.detectErrorCode,
              manualController: _ctrl.manualModelCtrl,
              manualHint: preset.defaultModel,
              onSelectModel: (id) => unawaited(_ctrl.handleModelSelected(id)),
              onManualChanged: (v) => _ctrl.onManualModelEdited(v, l10n),
              onRefresh: () => unawaited(_ctrl.detectModels(force: true)),
              onEnterManual: () => _ctrl.setManualMode(true),
              onExitManual: () => _ctrl.setManualMode(false),
            ),
            const SizedBox(height: 14),
            Row(children: [
              if (_ctrl.saving) SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.6, color: AppColors.textAccent))
              else Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: _ctrl.enabled ? AppColors.textIncome : AppColors.textSubtle)),
              const SizedBox(width: 8),
              Expanded(child: Text(statusText, style: SettingsStyle.sub.copyWith(fontSize: 11.5, color: _ctrl.enabled ? AppColors.textIncome : AppColors.textMuted))),
            ]),
            const SizedBox(height: 10),
            Text(l10n.settingsVoiceAiHint, style: SettingsStyle.sub.copyWith(fontSize: 11.5, height: 1.45)),
          ],
        );
      },
    );
  }
}
