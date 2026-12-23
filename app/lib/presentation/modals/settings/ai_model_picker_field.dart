import 'package:flutter/material.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/smart_input/ai_model_discovery_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/app_colors.dart';
import 'ai_model_picker_sheet.dart';
import 'settings_style.dart';

/// Displays auto-detected cloud AI models with picker trigger, loading indicator,
/// explicit error recovery (retry / optional manual override), and zero fake fallbacks.
class AiModelPickerField extends StatelessWidget {
  final List<AiDiscoveredModel> models;
  final String selectedModel;
  final bool loading, hasApiKey, needsValidEndpoint, manualMode, manualModelInvalid;
  final String? errorCode;
  final TextEditingController manualController;
  final String manualHint;
  final ValueChanged<String> onSelectModel, onManualChanged;
  final VoidCallback onRefresh, onEnterManual, onExitManual;

  const AiModelPickerField({
    super.key,
    required this.models,
    required this.selectedModel,
    required this.loading,
    required this.hasApiKey,
    required this.needsValidEndpoint,
    required this.manualMode,
    required this.manualModelInvalid,
    required this.errorCode,
    required this.manualController,
    required this.manualHint,
    required this.onSelectModel,
    required this.onManualChanged,
    required this.onRefresh,
    required this.onEnterManual,
    required this.onExitManual,
  });

  String _errorMessage(AppLocalizations l10n) => switch (errorCode) {
        'auth_error' => l10n.settingsVoiceAiModelErrAuth,
        'models_unsupported' => l10n.settingsVoiceAiModelErrUnsupported,
        'empty_models' => l10n.settingsVoiceAiModelErrEmpty,
        _ => l10n.settingsVoiceAiModelErrNetwork,
      };

  Future<void> _openPicker(BuildContext context) async {
    final picked = await AiModelPickerSheet.show(context, models: models, selectedId: selectedModel);
    if (picked != null && picked.isNotEmpty) onSelectModel(picked);
  }

  Widget _box({required Widget child, VoidCallback? onTap, Key? key, Color? borderColor}) {
    final box = Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: AppColors.canvasInputSearch,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor ?? AppColors.canvasBorder),
      ),
      child: child,
    );
    return onTap == null ? box : GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: box);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final canRefresh = hasApiKey && !needsValidEndpoint && !loading;
    final active = models.where((m) => m.id == selectedModel).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(child: Text(l10n.settingsVoiceAiModelPickerLabel, style: SettingsStyle.sub.copyWith(fontSize: 12))),
          if (!loading && models.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(l10n.settingsVoiceAiModelCount(models.length), style: SettingsStyle.sub.copyWith(fontSize: 11, color: AppColors.textSubtle)),
            ),
          if (canRefresh)
            GestureDetector(
              key: const Key('settings_voice_ai_refresh_models'),
              behavior: HitTestBehavior.opaque,
              onTap: onRefresh,
              child: Padding(padding: const EdgeInsets.all(2), child: Icon(Icons.refresh_rounded, size: 17, color: AppColors.textMuted)),
            ),
        ]),
        const SizedBox(height: 6),
        if (manualMode) ...[
          TextField(
            key: const Key('settings_voice_ai_model_field'),
            controller: manualController,
            onChanged: onManualChanged,
            style: SettingsStyle.title.copyWith(fontSize: 13),
            decoration: InputDecoration(
              hintText: manualHint.isNotEmpty ? manualHint : 'gpt-4o-mini',
              hintStyle: SettingsStyle.sub,
              filled: true,
              fillColor: AppColors.canvasInputSearch,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.canvasBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.canvasBorder)),
            ),
          ),
          if (manualModelInvalid)
            Padding(padding: const EdgeInsets.only(top: 4), child: Text(l10n.settingsVoiceAiModelBad, style: const TextStyle(fontSize: 11, color: AppColors.neoCoral))),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onExitManual,
              child: Text(l10n.settingsVoiceAiModelUseDetected, style: SettingsStyle.accent.copyWith(fontSize: 11.5)),
            ),
          ),
        ] else if (loading || (hasApiKey && !needsValidEndpoint && models.isEmpty && errorCode == null))
          _box(
            key: const Key('settings_voice_ai_model_loading'),
            child: Row(children: [
              SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.8, color: AppColors.textAccent)),
              const SizedBox(width: 10),
              Expanded(child: Text(l10n.settingsVoiceAiModelDetecting, style: SettingsStyle.sub.copyWith(fontSize: 12.5))),
            ]),
          )
        else if (!hasApiKey)
          _box(child: Text(l10n.settingsVoiceAiModelNeedKey, style: SettingsStyle.sub.copyWith(fontSize: 12.5)))
        else if (needsValidEndpoint)
          _box(child: Text(l10n.settingsVoiceAiModelNeedEndpoint, style: SettingsStyle.sub.copyWith(fontSize: 12.5)))
        else if (models.isNotEmpty)
          _box(
            key: const Key('settings_voice_ai_model_picker'),
            onTap: () => _openPicker(context),
            child: Row(children: [
              Icon(Icons.memory_rounded, size: 17, color: AppColors.textAccent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(active?.label ?? (selectedModel.isNotEmpty ? selectedModel : l10n.settingsVoiceAiModelSelectHint), style: SettingsStyle.title.copyWith(fontSize: 13.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (active?.displayName != null) Text(active!.id, style: SettingsStyle.sub.copyWith(fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              Icon(Icons.expand_more_rounded, size: 20, color: AppColors.textMuted),
            ]),
          )
        else ...[
          _box(
            key: const Key('settings_voice_ai_model_error'),
            borderColor: AppColors.neoCoral.withValues(alpha: 0.45),
            child: Text(_errorMessage(l10n), style: const TextStyle(fontSize: 12, color: AppColors.neoCoral, height: 1.4)),
          ),
          const SizedBox(height: 8),
          Row(children: [
            GestureDetector(key: const Key('settings_voice_ai_retry_models'), behavior: HitTestBehavior.opaque, onTap: onRefresh, child: Text(l10n.settingsVoiceAiModelRetry, style: SettingsStyle.accent.copyWith(fontSize: 12))),
            const SizedBox(width: 16),
            GestureDetector(key: const Key('settings_voice_ai_manual_model_toggle'), behavior: HitTestBehavior.opaque, onTap: onEnterManual, child: Text(l10n.settingsVoiceAiModelManualToggle, style: SettingsStyle.sub.copyWith(fontSize: 12))),
          ]),
        ],
      ],
    );
  }
}
