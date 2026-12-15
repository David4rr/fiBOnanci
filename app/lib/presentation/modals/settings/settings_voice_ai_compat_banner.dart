import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/smart_input/local_llm_compatibility.dart';
import '../../../core/smart_input/local_llm_model_manager.dart';
import '../../theme/app_colors.dart';
import 'settings_style.dart';

Color _colorForTier(LlmCompatibilityTier tier) => switch (tier) {
      LlmCompatibilityTier.recommended => AppColors.textIncome,
      LlmCompatibilityTier.compatible => AppColors.textAccent,
      LlmCompatibilityTier.limited => AppColors.neoCoral,
      LlmCompatibilityTier.incompatible => AppColors.neoCoral,
    };

IconData _iconForTier(LlmCompatibilityTier tier) => switch (tier) {
      LlmCompatibilityTier.recommended => Icons.verified_rounded,
      LlmCompatibilityTier.compatible => Icons.check_circle_outline_rounded,
      LlmCompatibilityTier.limited => Icons.warning_amber_rounded,
      LlmCompatibilityTier.incompatible => Icons.error_outline_rounded,
    };

class SettingsVoiceAiCompatBanner extends StatelessWidget {
  final DeviceLlmSpecs specs;
  const SettingsVoiceAiCompatBanner({super.key, required this.specs});

  @override
  Widget build(BuildContext context) {
    final advice = LocalLlmCompatibility.evaluateDevice(specs);
    final accent = _colorForTier(advice.tier);
    return Container(
      key: const Key('voice_ai_compat_banner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_iconForTier(advice.tier), color: accent, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(advice.headline, style: SettingsStyle.title.copyWith(fontSize: 12.5, color: accent)),
                const SizedBox(height: 2),
                Text(advice.detail, style: SettingsStyle.sub.copyWith(fontSize: 11, height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LlmPresetBadge extends StatelessWidget {
  final LlmPresetRecommendation rec;
  const LlmPresetBadge({super.key, required this.rec});

  @override
  Widget build(BuildContext context) {
    final accent = _colorForTier(rec.tier);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        rec.badgeText,
        style: SettingsStyle.sub.copyWith(fontSize: 10, fontWeight: FontWeight.w700, color: accent),
      ),
    );
  }
}

class LlmPresetOptionCard extends StatelessWidget {
  final LocalLlmPreset preset;
  final bool selected;
  final LlmPresetRecommendation? rec;
  final VoidCallback? onTap;

  const LlmPresetOptionCard({super.key, required this.preset, required this.selected, this.rec, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.textAccent.withValues(alpha: 0.1) : AppColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? AppColors.textAccent.withValues(alpha: 0.7) : Colors.transparent),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(child: Text(preset.name, style: SettingsStyle.title.copyWith(fontSize: 12.5))),
                Text(preset.sizeLabel, style: SettingsStyle.sub.copyWith(fontSize: 11.5)),
              ]),
              if (rec != null) ...[
                const SizedBox(height: 5),
                Row(children: [
                  LlmPresetBadge(rec: rec!),
                  const SizedBox(width: 6),
                  Expanded(child: Text(rec!.reason, style: SettingsStyle.sub.copyWith(fontSize: 10.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class LlmInstalledModelCard extends StatelessWidget {
  final String modelPath;
  final bool hasFile;
  final String? sizeMb;
  final VoidCallback onDelete;

  const LlmInstalledModelCard({
    super.key,
    required this.modelPath,
    required this.hasFile,
    required this.sizeMb,
    required this.onDelete,
  });

  static String _displayName(String modelPath) {
    final base = p.basename(modelPath);
    for (final preset in LocalLlmModelManager.presets) {
      if (preset.fileName == base) return preset.name;
    }
    return base;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(hasFile ? Icons.check_circle_rounded : Icons.memory_rounded, size: 20, color: hasFile ? AppColors.textIncome : AppColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hasFile ? _displayName(modelPath) : l10n.settingsVoiceAiNoModel, style: SettingsStyle.title.copyWith(fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(hasFile && sizeMb != null ? l10n.settingsVoiceAiModelReadySub(sizeMb!) : l10n.settingsVoiceAiModelEmptySub, style: SettingsStyle.sub.copyWith(fontSize: 11)),
              ],
            ),
          ),
          if (hasFile) IconButton(icon: Icon(Icons.delete_outline_rounded, color: AppColors.neoCoral, size: 20), onPressed: onDelete),
        ],
      ),
    );
  }
}
