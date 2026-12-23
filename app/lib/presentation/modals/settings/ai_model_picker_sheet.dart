import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/smart_input/ai_model_discovery_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/common/common_widgets.dart';
import 'settings_style.dart';

/// Searchable bottom sheet listing live-detected cloud AI models for 1-tap selection.
class AiModelPickerSheet extends StatefulWidget {
  final List<AiDiscoveredModel> models;
  final String selectedId;

  const AiModelPickerSheet({super.key, required this.models, required this.selectedId});

  static Future<String?> show(
    BuildContext context, {
    required List<AiDiscoveredModel> models,
    required String selectedId,
  }) {
    if (models.isEmpty) return Future<String?>.value(null);
    HapticFeedback.selectionClick();
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvasBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => AiModelPickerSheet(models: models, selectedId: selectedId),
    );
  }

  @override
  State<AiModelPickerSheet> createState() => _AiModelPickerSheetState();
}

class _AiModelPickerSheetState extends State<AiModelPickerSheet> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final showSearch = widget.models.length > 6;
    final filtered = _query.isEmpty
        ? widget.models
        : widget.models.where((m) => m.id.toLowerCase().contains(_query) || m.label.toLowerCase().contains(_query)).toList();
    final maxHeight = MediaQuery.sizeOf(context).height * 0.68;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(child: ModalGrabHandle(padding: EdgeInsets.only(bottom: 10))),
              Text(l10n.settingsVoiceAiModelSheetTitle, style: AppTypography.sectionTitle),
              if (showSearch) ...[
                const SizedBox(height: 12),
                TextField(
                  key: const Key('settings_voice_ai_model_search'),
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                  style: SettingsStyle.title.copyWith(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: l10n.settingsVoiceAiModelSearchHint,
                    hintStyle: SettingsStyle.sub,
                    prefixIcon: Icon(Icons.search_rounded, size: 18, color: AppColors.textMuted),
                    filled: true,
                    fillColor: AppColors.canvasInputSearch,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.canvasBorder)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.canvasBorder)),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Flexible(
                child: filtered.isEmpty
                    ? Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(l10n.settingsVoiceAiModelNoMatch, style: SettingsStyle.sub)))
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const BouncingScrollPhysics(),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final m = filtered[i];
                          final isSelected = m.id == widget.selectedId;
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () { HapticFeedback.selectionClick(); Navigator.of(context).pop(m.id); },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                              margin: const EdgeInsets.only(bottom: 4),
                              decoration: BoxDecoration(
                                color: isSelected ? AppColors.textAccent.withValues(alpha: 0.12) : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(m.label, style: SettingsStyle.title.copyWith(fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500)),
                                      if (m.displayName != null) Text(m.id, style: SettingsStyle.sub.copyWith(fontSize: 11)),
                                    ],
                                  ),
                                ),
                                if (isSelected) Icon(Icons.check_rounded, size: 17, color: AppColors.textAccent),
                              ]),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
