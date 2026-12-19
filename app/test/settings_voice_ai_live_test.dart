import 'package:fibonanci_app/core/storage/voice_ai_settings_storage.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_voice_ai_sub_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => VoiceAiSettingsStorage.resetForTest());
  tearDown(() => VoiceAiSettingsStorage.resetForTest());

  Widget wrap() => const MaterialApp(
        locale: Locale('id'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SettingsVoiceAiSubPage()),
      );

  testWidgets('supports multi-provider selection (Gemini -> Grok xAI), live auto-save, and clear-key auto-OFF', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.text('Simpan Konfigurasi'), findsNothing);
    expect(find.text('Local LLM (Offline)'), findsNothing);
    expect(find.byKey(const Key('settings_voice_ai_provider_field')), findsOneWidget);

    // Turning ON without key keeps toggle OFF.
    await tester.tap(find.byKey(const Key('settings_voice_ai_switch')));
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.isEnabled, isFalse);

    // Enter Gemini key and toggle ON immediately.
    await tester.enterText(find.byKey(const Key('settings_voice_ai_key_field')), 'AIzaFirstKey');
    await tester.tap(find.byKey(const Key('settings_voice_ai_switch')));
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.isActive, isTrue);
    expect(VoiceAiSettingsStorage.provider, 'gemini');
    expect(VoiceAiSettingsStorage.apiKey, 'AIzaFirstKey');

    // Switch provider to Grok (xAI) via dropdown and verify default model updates.
    await tester.tap(find.byKey(const Key('settings_voice_ai_provider_field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grok (xAI)').last);
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.provider, 'xai');
    expect(VoiceAiSettingsStorage.effectiveModel, 'grok-4.1-fast');

    // Edit API key and model live.
    await tester.enterText(find.byKey(const Key('settings_voice_ai_key_field')), 'xai-live-key');
    await tester.enterText(find.byKey(const Key('settings_voice_ai_model_field')), 'grok-4.7');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.isActive, isTrue);
    expect(VoiceAiSettingsStorage.apiKey, 'xai-live-key');
    expect(VoiceAiSettingsStorage.effectiveModel, 'grok-4.7');

    // Clearing key while ON automatically turns toggle OFF.
    await tester.enterText(find.byKey(const Key('settings_voice_ai_key_field')), '');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.isActive, isFalse);
    expect(VoiceAiSettingsStorage.isEnabled, isFalse);
  });
}
