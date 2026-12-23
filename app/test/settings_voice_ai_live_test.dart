import 'dart:async';

import 'package:fibonanci_app/core/smart_input/ai_model_discovery_service.dart';
import 'package:fibonanci_app/core/smart_input/gemini_rest_client.dart';
import 'package:fibonanci_app/core/storage/voice_ai_settings_storage.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_voice_ai_sub_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    VoiceAiSettingsStorage.resetForTest();
    AiModelDiscoveryService.resetForTest();
  });

  tearDown(() {
    AiModelDiscoveryService.resetForTest();
    VoiceAiSettingsStorage.resetForTest();
  });

  Widget wrap() => const MaterialApp(
        locale: Locale('id'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SettingsVoiceAiSubPage()),
      );

  testWidgets('auto-detects available models on API key entry, selects via picker, switches provider, and auto-OFF on clear', (tester) async {
    AiModelDiscoveryService.setFetcherForTest(({required providerId, required apiKey, customEndpoint = ''}) async {
      if (providerId == 'gemini') {
        return const [
          AiDiscoveredModel(id: 'gemini-2.5-flash', displayName: 'Gemini 2.5 Flash'),
          AiDiscoveredModel(id: 'gemini-2.5-pro', displayName: 'Gemini 2.5 Pro'),
        ];
      }
      if (providerId == 'xai') {
        return const [
          AiDiscoveredModel(id: 'grok-4.1-fast', displayName: 'Grok 4.1 Fast'),
          AiDiscoveredModel(id: 'grok-4.7', displayName: 'Grok 4.7'),
        ];
      }
      return const [];
    });

    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    // No manual typing model field shown by default.
    expect(find.byKey(const Key('settings_voice_ai_model_field')), findsNothing);
    expect(find.byKey(const Key('settings_voice_ai_provider_field')), findsOneWidget);

    // Turning ON without key keeps toggle OFF.
    await tester.tap(find.byKey(const Key('settings_voice_ai_switch')));
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.isEnabled, isFalse);

    // Enter Gemini key -> auto-detect populates picker and auto-selects Gemini 2.5 Flash.
    await tester.enterText(find.byKey(const Key('settings_voice_ai_key_field')), 'AIzaFirstKey');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings_voice_ai_model_picker')), findsOneWidget);
    expect(find.text('Gemini 2.5 Flash'), findsOneWidget);
    expect(VoiceAiSettingsStorage.effectiveModel, 'gemini-2.5-flash');

    // Toggle ON and select another detected model via picker sheet.
    await tester.tap(find.byKey(const Key('settings_voice_ai_switch')));
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.isActive, isTrue);

    await tester.tap(find.byKey(const Key('settings_voice_ai_model_picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gemini 2.5 Pro'));
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.effectiveModel, 'gemini-2.5-pro');

    // Switch provider to Grok (xAI) -> auto-detects xAI models and allows picking Grok 4.7.
    await tester.tap(find.byKey(const Key('settings_voice_ai_provider_field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grok (xAI)').last);
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.provider, 'xai');
    expect(VoiceAiSettingsStorage.effectiveModel, 'grok-4.1-fast');

    await tester.tap(find.byKey(const Key('settings_voice_ai_model_picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grok 4.7'));
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.effectiveModel, 'grok-4.7');

    // Clearing key clears detected picker and auto-turns toggle OFF.
    await tester.enterText(find.byKey(const Key('settings_voice_ai_key_field')), '');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings_voice_ai_model_picker')), findsNothing);
    expect(VoiceAiSettingsStorage.isActive, isFalse);
    expect(VoiceAiSettingsStorage.isEnabled, isFalse);
  });

  testWidgets('smart-detects provider from pasted API key and avoids error flash during debounce', (tester) async {
    AiModelDiscoveryService.setFetcherForTest(({required providerId, required apiKey, customEndpoint = ''}) async {
      if (providerId == 'groq') {
        return const [AiDiscoveredModel(id: 'openai/gpt-oss-120b', displayName: 'GPT OSS 120B')];
      }
      return const [];
    });

    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.provider, 'gemini');

    await tester.enterText(find.byKey(const Key('settings_voice_ai_key_field')), 'gsk_1234567890test');
    await tester.pump();
    // During debounce before fetch finishes, MUST show loading box — never red error flash.
    expect(find.byKey(const Key('settings_voice_ai_model_error')), findsNothing);
    expect(find.byKey(const Key('settings_voice_ai_model_loading')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.provider, 'groq');
    expect(VoiceAiSettingsStorage.effectiveModel, 'openai/gpt-oss-120b');
    expect(find.text('GPT OSS 120B'), findsOneWidget);
  });

  testWidgets('surfaces auth errors with zero fake models, supports manual override, and discards stale async races', (tester) async {
    final slowFirst = Completer<List<AiDiscoveredModel>>();
    var callCount = 0;
    AiModelDiscoveryService.setFetcherForTest(({required providerId, required apiKey, customEndpoint = ''}) {
      callCount++;
      if (apiKey == 'AIzaBadKey') {
        return Future.error(const AiProviderException('auth_error', 'Rejected', statusCode: 401));
      }
      if (apiKey == 'AIzaSlowKey') return slowFirst.future;
      return Future.value(const [AiDiscoveredModel(id: 'gemini-2.5-pro', displayName: 'Gemini 2.5 Pro')]);
    });

    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    // Invalid key shows clean error state with zero fake dropdown models.
    await tester.enterText(find.byKey(const Key('settings_voice_ai_key_field')), 'AIzaBadKey');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings_voice_ai_model_error')), findsOneWidget);
    expect(find.byKey(const Key('settings_voice_ai_model_picker')), findsNothing);

    // Optional manual override is available only on failure if user taps it.
    await tester.tap(find.byKey(const Key('settings_voice_ai_manual_model_toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings_voice_ai_model_field')), findsOneWidget);

    // Trigger slow request, then supersede with newer key -> stale response must be discarded.
    await tester.enterText(find.byKey(const Key('settings_voice_ai_key_field')), 'AIzaSlowKey');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(callCount, greaterThanOrEqualTo(2));

    await tester.enterText(find.byKey(const Key('settings_voice_ai_key_field')), 'AIzaFastKey');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.effectiveModel, 'gemini-2.5-pro');

    // Now resolve the older slow request with a different model -> MUST NOT overwrite!
    slowFirst.complete(const [AiDiscoveredModel(id: 'gemini-stale-old')]);
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.effectiveModel, 'gemini-2.5-pro');
  });
}
