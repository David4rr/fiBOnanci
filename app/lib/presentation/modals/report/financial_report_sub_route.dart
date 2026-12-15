import '../../../core/storage/voice_ai_settings_storage.dart';
import '../../../l10n/app_localizations.dart';

enum ReportSubRoute {
  aiAdvisor,
  history;

  String localizedTitle(AppLocalizations l10n) => switch (this) {
        ReportSubRoute.aiAdvisor => l10n.reportAiTitle,
        ReportSubRoute.history => l10n.historyTitleDefault,
      };

  String localizedSubtitle(AppLocalizations l10n) => switch (this) {
        ReportSubRoute.aiAdvisor =>
          VoiceAiSettingsStorage.mode == 'local' ? l10n.reportAiSubLocal : l10n.reportAiSubGemini,
        ReportSubRoute.history => l10n.financialReportTitle,
      };
}
