import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fibonanci_app/core/storage/profile_preferences_storage.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_blur_effects_sub_page.dart';
import 'package:fibonanci_app/presentation/theme/app_theme.dart';
import 'package:fibonanci_app/presentation/widgets/common/progressive_status_bar_blur.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late File prefsFile;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fibonanci_blur_prefs_');
    prefsFile = File('${tempDir.path}/prefs.json');
    ProfilePreferencesStorage.setStorageFile(prefsFile);
    blurEffectsEnabledNotifier.value = false;
  });

  tearDown(() async {
    blurEffectsEnabledNotifier.value = false;
    ProfilePreferencesStorage.resetForTest();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  testWidgets('ProgressiveStatusBarBlur renders zero BackdropFilters when OFF or topPadding is 0', (tester) async {
    final notifier = ValueNotifier<bool>(false);
    addTearDown(notifier.dispose);

    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(padding: EdgeInsets.only(top: 44)),
        child: Scaffold(
          body: Stack(
            children: [
              const SizedBox.expand(),
              Positioned(top: 0, left: 0, right: 0, child: ProgressiveStatusBarBlur(enabledNotifier: notifier)),
            ],
          ),
        ),
      ),
    ));
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byKey(const Key('progressive_status_bar_blur')), findsNothing);

    notifier.value = true;
    await tester.pump();
    expect(find.byKey(const Key('progressive_status_bar_blur')), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNWidgets(4));
    expect(tester.getSize(find.byKey(const Key('progressive_status_bar_blur'))).height, 66.0);

    final filters = tester.widgetList<BackdropFilter>(find.byType(BackdropFilter)).toList();
    expect(filters[0].filter, ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0));
    expect(filters[3].filter, ImageFilter.blur(sigmaX: 1.4, sigmaY: 1.4));

    // Zero top padding hides overlay safely.
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(padding: EdgeInsets.zero),
        child: Scaffold(
          body: ProgressiveStatusBarBlur(enabledNotifier: notifier),
        ),
      ),
    ));
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('SettingsBlurEffectsSubPage toggles notifier live', (tester) async {
    ProfilePreferencesStorage.setStorageFile(null);
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SettingsBlurEffectsSubPage()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Efek Blur'), findsOneWidget);
    expect(find.text('Nonaktif'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings_blur_effects_switch')));
    await tester.pumpAndSettle();

    expect(blurEffectsEnabledNotifier.value, isTrue);
    expect(ProfilePreferencesStorage.getBlurEffectsEnabled(), isTrue);
    expect(find.text('Aktif'), findsOneWidget);
  });

  test('persists blur_effects_enabled and ignores malformed non-bool values on load', () async {
    await ProfilePreferencesStorage.setBlurEffectsEnabled(true);
    ProfilePreferencesStorage.setStorageFile(prefsFile);
    await ProfilePreferencesStorage.load();
    expect(ProfilePreferencesStorage.getBlurEffectsEnabled(), isTrue);

    await prefsFile.writeAsString('{"blur_effects_enabled":"yes"}');
    ProfilePreferencesStorage.setStorageFile(prefsFile);
    await ProfilePreferencesStorage.load();
    expect(ProfilePreferencesStorage.getBlurEffectsEnabled(), isFalse);
  });
}
