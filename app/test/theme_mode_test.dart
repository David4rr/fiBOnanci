import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fibonanci_app/core/storage/profile_preferences_storage.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_theme_selector.dart';
import 'package:fibonanci_app/presentation/theme/app_colors.dart';
import 'package:fibonanci_app/presentation/theme/app_theme.dart';
import 'package:fibonanci_app/presentation/theme/app_typography.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late File storageFile;
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fibonanci_theme_test_');
    storageFile = File('${tempDir.path}/test_prefs.json');
    ProfilePreferencesStorage.setStorageFile(storageFile);
  });

  tearDown(() async {
    ProfilePreferencesStorage.resetForTest();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
    AppColors.updateBrightness(Brightness.dark);
    themeModeNotifier.value = ThemeMode.system;
  });

  group('AppPalette & AppColors Brightness Tests', () {
    test('Dark palette values are active when Brightness.dark', () {
      AppColors.updateBrightness(Brightness.dark);

      expect(AppColors.isDark, isTrue);
      expect(AppColors.canvasBg, const Color(0xFF0C0D11));
      expect(AppColors.canvasCardSurface, const Color(0xFF17181F));
      expect(AppColors.textPrimary, Colors.white);
      expect(AppColors.textWhite, Colors.white);
      expect(AppTypography.modalTitle.color, Colors.white);
      expect(AppTypography.heroGreeting.color, Colors.white);
    });

    test('Light palette values are active when Brightness.light', () {
      AppColors.updateBrightness(Brightness.light);

      expect(AppColors.isDark, isFalse);
      expect(AppColors.canvasBg, const Color(0xFFEFF5EA));
      expect(AppColors.canvasCardSurface, const Color(0xFFFFFFFF));
      expect(AppColors.textPrimary, const Color(0xFF111317));
      expect(AppColors.textWhite, const Color(0xFF111317));
      expect(AppColors.borderSubtle, const Color(0x14111317));
      expect(AppTypography.modalTitle.color, const Color(0xFF111317));
      expect(AppTypography.heroGreeting.color, const Color(0xFF111317));
    });

    test('Brand accents adapt appropriately across themes', () {
      AppColors.updateBrightness(Brightness.dark);
      expect(AppColors.neoChartreuse, const Color(0xFFD4F442));
      expect(AppColors.neoMint, const Color(0xFF7DF24E));
      expect(AppColors.textAccent, const Color(0xFFD4F442));
      expect(AppColors.textIncome, const Color(0xFF7DF24E));
      expect(AppColors.statusComfortable, const Color(0xFFD4F442));

      AppColors.updateBrightness(Brightness.light);
      expect(AppColors.palette.neoChartreuse, const Color(0xFFC2EA5E));
      expect(AppColors.palette.neoMint, const Color(0xFF8BE28B));
      expect(AppColors.textAccent, const Color(0xFF111317));
      expect(AppColors.textIncome, const Color(0xFF0F766E));
      expect(AppColors.statusComfortable, const Color(0xFF111317));
    });
  });

  group('AppTheme & Storage Tests', () {
    test('parseAppThemeMode correctly converts strings to ThemeMode', () {
      expect(parseAppThemeMode('system'), ThemeMode.system);
      expect(parseAppThemeMode('dark'), ThemeMode.dark);
      expect(parseAppThemeMode('light'), ThemeMode.light);
      expect(parseAppThemeMode('invalid'), ThemeMode.system);
      expect(parseAppThemeMode(null), ThemeMode.system);
    });

    test('ThemeMode persists to ProfilePreferencesStorage', () async {
      setAppThemeMode(ThemeMode.light);
      expect(themeModeNotifier.value, ThemeMode.light);

      final stored = ProfilePreferencesStorage.getThemeMode();
      expect(stored, 'light');

      setAppThemeMode(ThemeMode.dark);
      expect(themeModeNotifier.value, ThemeMode.dark);
      expect(ProfilePreferencesStorage.getThemeMode(), 'dark');

      setAppThemeMode(ThemeMode.system);
      expect(themeModeNotifier.value, ThemeMode.system);
      expect(ProfilePreferencesStorage.getThemeMode(), 'system');
    });
  });

  group('SettingsThemeSelector & SettingsThemeSubPage Widget Tests', () {
    testWidgets('SettingsThemeSelector renders clean navigation row with chevron', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsThemeSelector(onTap: () => tapped = true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tema Tampilan'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
      expect(find.text('Sistem'), findsNothing);
      await tester.tap(find.byKey(const Key('settings_theme_menu_row')));
      expect(tapped, isTrue);
    });

    testWidgets('SettingsThemeSubPage displays 3 options and updates themeModeNotifier', (tester) async {
      themeModeNotifier.value = ThemeMode.system;

      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: SettingsThemeSubPage())),
      );
      await tester.pumpAndSettle();

      expect(find.text('PILIH TAMPILAN'), findsOneWidget);
      expect(find.text('Sistem'), findsOneWidget);
      expect(find.text('Terang'), findsOneWidget);
      expect(find.text('Gelap'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings_theme_light')));
      await tester.pumpAndSettle();
      expect(themeModeNotifier.value, ThemeMode.light);

      await tester.tap(find.byKey(const Key('settings_theme_dark')));
      await tester.pumpAndSettle();
      expect(themeModeNotifier.value, ThemeMode.dark);

      await tester.tap(find.byKey(const Key('settings_theme_system')));
      await tester.pumpAndSettle();
      expect(themeModeNotifier.value, ThemeMode.system);
    });
  });
}
