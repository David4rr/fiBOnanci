import 'dart:io';
import 'dart:ui';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/core/storage/profile_preferences_storage.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/modals/profile_modal.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_blur_effects_sub_page.dart';
import 'package:fibonanci_app/presentation/screens/dashboard_screen.dart';
import 'package:fibonanci_app/presentation/screens/settings_screen.dart';
import 'package:fibonanci_app/presentation/screens/wallet_screen.dart';
import 'package:fibonanci_app/presentation/theme/app_theme.dart';
import 'package:fibonanci_app/presentation/widgets/common/common_widgets.dart';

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

  test('stepForScrollOffset handles extreme, NaN, negative, and boundary scroll offsets', () {
    expect(ProgressiveStatusBarBlur.stepForScrollOffset(0.0), 0);
    expect(ProgressiveStatusBarBlur.stepForScrollOffset(0.5), 0);
    expect(ProgressiveStatusBarBlur.stepForScrollOffset(-42.0), 0);
    expect(ProgressiveStatusBarBlur.stepForScrollOffset(double.nan), 0);
    expect(ProgressiveStatusBarBlur.stepForScrollOffset(double.infinity), 0);
    expect(ProgressiveStatusBarBlur.stepForScrollOffset(double.negativeInfinity), 0);
    expect(ProgressiveStatusBarBlur.stepForScrollOffset(10.0, rampDistance: 0), 0);
    expect(ProgressiveStatusBarBlur.stepForScrollOffset(1.0), 1);
    expect(ProgressiveStatusBarBlur.stepForScrollOffset(14.0), 4);
    expect(ProgressiveStatusBarBlur.stepForScrollOffset(28.0), ProgressiveStatusBarBlur.maxStep);
    expect(ProgressiveStatusBarBlur.stepForScrollOffset(9999.0), ProgressiveStatusBarBlur.maxStep);
  });

  testWidgets('ProgressiveStatusBarBlur mounts 0 BackdropFilters when OFF/idle and <=2 lightweight filters when scrolled', (tester) async {
    final enabled = ValueNotifier<bool>(false);
    final step = ValueNotifier<int>(0);
    addTearDown(() {
      enabled.dispose();
      step.dispose();
    });

    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(padding: EdgeInsets.only(top: 44)),
        child: Scaffold(
          body: Stack(
            children: [
              const SizedBox.expand(),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ProgressiveStatusBarBlur(enabledNotifier: enabled, stepListenable: step),
              ),
            ],
          ),
        ),
      ),
    ));

    // Disabled -> zero filters.
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byKey(const Key('progressive_status_bar_blur')), findsNothing);

    // Enabled at scroll step 0 -> still zero filters (120Hz zero-idle-cost invariant).
    enabled.value = true;
    await tester.pump();
    expect(find.byType(BackdropFilter), findsNothing);

    // Low scroll step 1 -> only 1 lightweight filter (bottom sigma below threshold).
    step.value = 1;
    await tester.pump();
    expect(find.byKey(const Key('progressive_status_bar_blur')), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);

    // Full scrolled state -> at most 2 lightweight clipped filters (6.5 & 2.2).
    step.value = ProgressiveStatusBarBlur.maxStep;
    await tester.pump();
    expect(find.byType(BackdropFilter), findsNWidgets(2));
    expect(tester.getSize(find.byKey(const Key('progressive_status_bar_blur'))).height, 62.0);
    final filters = tester.widgetList<BackdropFilter>(find.byType(BackdropFilter)).toList();
    expect(filters[0].filter, ImageFilter.blur(sigmaX: 6.5, sigmaY: 6.5, tileMode: TileMode.clamp));
    expect(filters[1].filter, ImageFilter.blur(sigmaX: 2.2, sigmaY: 2.2, tileMode: TileMode.clamp));

    // Returning to step 0 unmounts all BackdropFilters again.
    step.value = 0;
    await tester.pump();
    expect(find.byType(BackdropFilter), findsNothing);

    // Zero top padding hides status-bar-only overlay safely.
    step.value = ProgressiveStatusBarBlur.maxStep;
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(padding: EdgeInsets.zero),
        child: Scaffold(body: ProgressiveStatusBarBlur(enabledNotifier: enabled, stepListenable: step)),
      ),
    ));
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('StatusBarBlurScrollHost toggles blur on vertical scroll, turns off at top, and ignores horizontal scroll', (tester) async {
    blurEffectsEnabledNotifier.value = true;
    final vCtrl = ScrollController();
    final hCtrl = ScrollController();
    addTearDown(() {
      vCtrl.dispose();
      hCtrl.dispose();
    });

    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(padding: EdgeInsets.only(top: 44)),
        child: Scaffold(
          body: StatusBarBlurScrollHost(
            child: ListView(
              controller: vCtrl,
              children: [
                SizedBox(
                  height: 80,
                  child: ListView(
                    controller: hCtrl,
                    scrollDirection: Axis.horizontal,
                    children: const [SizedBox(width: 1200)],
                  ),
                ),
                const SizedBox(height: 1600),
              ],
            ),
          ),
        ),
      ),
    ));

    // At top -> blur OFF.
    expect(find.byType(BackdropFilter), findsNothing);

    // Horizontal scroll must NOT activate status bar blur.
    hCtrl.jumpTo(200);
    await tester.pump();
    expect(find.byType(BackdropFilter), findsNothing);

    // Vertical scroll down -> blur activates with lightweight <=2 filters.
    vCtrl.jumpTo(60);
    await tester.pump();
    expect(find.byType(BackdropFilter), findsNWidgets(2));

    // Scroll back to top -> blur toggles OFF.
    vCtrl.jumpTo(0);
    await tester.pump();
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('SettingsBlurEffectsSubPage toggles notifier live', (tester) async {
    ProfilePreferencesStorage.setStorageFile(null);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SettingsBlurEffectsSubPage())));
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

  testWidgets('Home, Wallets, SettingsScreen, and ProfileModal scroll behind status bar and toggle blur on scroll', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = DriftFinanceRepository(db);
    final bloc = FinanceBloc(repository: repo);
    addTearDown(() async {
      await bloc.close();
      await db.close();
    });

    Widget wrapScreen(Widget screen) => BlocProvider<FinanceBloc>.value(
          value: bloc,
          child: MaterialApp(
            locale: const Locale('id'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: MediaQuery(
              data: const MediaQueryData(padding: EdgeInsets.only(top: 44)),
              child: screen,
            ),
          ),
        );

    blurEffectsEnabledNotifier.value = true;
    for (final screen in [const WalletScreen(), const DashboardScreen()]) {
      await tester.pumpWidget(wrapScreen(screen));
      await tester.pump();
      expect(tester.getRect(find.byType(CustomScrollView)).top, 0.0, reason: '${screen.runtimeType} must extend behind status bar');
      expect(tester.widget<SafeArea>(find.byType(SafeArea).first).top, isFalse);
      expect(find.byType(BackdropFilter), findsNothing, reason: '${screen.runtimeType} must keep blur OFF at scroll 0');
    }

    // SettingsScreen: scrolls from y=0 behind status bar, toggles blur on scroll, shows solid backing when blur is OFF.
    await tester.pumpWidget(wrapScreen(const SettingsScreen()));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const ValueKey('settings_root'))).top, 0.0);
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byKey(const Key('status_bar_solid_header_backing')), findsNothing);

    await tester.drag(find.byKey(const ValueKey('settings_root')), const Offset(0, -160));
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNWidgets(2));

    // Toggle blur OFF -> zero BackdropFilters + solid header backing prevents overlap.
    blurEffectsEnabledNotifier.value = false;
    await tester.pump();
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byKey(const Key('status_bar_solid_header_backing')), findsOneWidget);

    // ProfileModal also extends edge-to-edge behind status bar.
    blurEffectsEnabledNotifier.value = true;
    await tester.pumpWidget(wrapScreen(const ProfileModal(walletCount: 0, txCount: 0)));
    await tester.pumpAndSettle();
    expect(tester.widget<SafeArea>(find.byType(SafeArea).first).top, isFalse);
    expect(find.byType(StatusBarBlurScrollHost), findsOneWidget);
  });
}
