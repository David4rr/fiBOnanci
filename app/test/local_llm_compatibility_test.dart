import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fibonanci_app/core/smart_input/local_llm_compatibility.dart';
import 'package:fibonanci_app/core/smart_input/local_llm_model_manager.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_voice_ai_local_section.dart';

void main() {
  tearDown(() => LocalLlmCompatibility.overrideSpecsForTest = null);

  test('evaluates 32-bit and low-RAM phones as incompatible for local Qwen', () {
    const lowEnd = DeviceLlmSpecs(abi: 'armeabi-v7a', is64Bit: false, totalRamMb: 2048, freeStorageMb: 4000);
    final advice = LocalLlmCompatibility.evaluateDevice(lowEnd);
    expect(advice.tier, LlmCompatibilityTier.incompatible);

    final rec05 = LocalLlmCompatibility.evaluatePreset(preset: LocalLlmModelManager.presets[0], specs: lowEnd);
    expect(rec05.tier, LlmCompatibilityTier.incompatible);
  });

  test('recommends 0.5B for 4GB 64-bit phones and marks 1.5B as limited', () {
    const mid = DeviceLlmSpecs(abi: 'arm64-v8a', is64Bit: true, totalRamMb: 4096, freeStorageMb: 8000);
    final rec05 = LocalLlmCompatibility.evaluatePreset(preset: LocalLlmModelManager.presets[0], specs: mid);
    final rec15 = LocalLlmCompatibility.evaluatePreset(preset: LocalLlmModelManager.presets[1], specs: mid);
    expect(rec05.tier, LlmCompatibilityTier.recommended);
    expect(rec15.tier, LlmCompatibilityTier.limited);
  });

  testWidgets('SettingsVoiceAiLocalSection renders compatibility banner and badges', (tester) async {
    LocalLlmCompatibility.overrideSpecsForTest = const DeviceLlmSpecs(
      abi: 'arm64-v8a',
      is64Bit: true,
      totalRamMb: 4096,
      freeStorageMb: 8192,
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: SettingsVoiceAiLocalSection(modelPath: '', onModelPathChanged: (_) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('voice_ai_compat_banner')), findsOneWidget);
    expect(find.text('Direkomendasikan'), findsOneWidget);
    expect(find.text('Kurang Disarankan'), findsOneWidget);
    expect(find.byKey(const Key('voice_ai_custom_url_field')), findsNothing);

    await tester.tap(find.byKey(const Key('voice_ai_advanced_url_toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('voice_ai_custom_url_field')), findsOneWidget);
  });
}
