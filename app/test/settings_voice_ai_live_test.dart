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

  testWidgets('toggle activates immediately without a Save button and live-updates mode & API key', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.text('Simpan Konfigurasi'), findsNothing);

    // Turning ON in local mode without model keeps toggle OFF.
    await tester.tap(find.byKey(const Key('settings_voice_ai_switch')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    expect(VoiceAiSettingsStorage.isEnabled, isFalse);

    // Switch to API mode, enter key, then toggle ON immediately (even before debounce).
    await tester.tap(find.byKey(const Key('settings_voice_ai_mode_api')));
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.mode, 'api');
    expect(find.byKey(const Key('settings_voice_ai_key_field')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('settings_voice_ai_key_field')), 'AIzaFirstKey');
    await tester.tap(find.byKey(const Key('settings_voice_ai_switch')));
    await tester.pumpAndSettle();

    expect(VoiceAiSettingsStorage.isActive, isTrue);
    expect(VoiceAiSettingsStorage.mode, 'api');
    expect(VoiceAiSettingsStorage.apiKey, 'AIzaFirstKey');

    // Editing key while toggle is ON live-updates after debounce.
    await tester.enterText(find.byKey(const Key('settings_voice_ai_key_field')), 'AIzaUpdatedKey');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.isActive, isTrue);
    expect(VoiceAiSettingsStorage.apiKey, 'AIzaUpdatedKey');

    // Clearing key while toggle is ON turns toggle OFF cleanly.
    await tester.enterText(find.byKey(const Key('settings_voice_ai_key_field')), '');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(VoiceAiSettingsStorage.isActive, isFalse);
    expect(VoiceAiSettingsStorage.isEnabled, isFalse);
  });
}
