import 'package:fibonanci_app/core/smart_input/smart_input_bridge.dart';
import 'package:fibonanci_app/core/smart_input/smart_transaction_draft.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/presentation/modals/pocket/pocket_celengan_banners.dart';
import 'package:fibonanci_app/presentation/modals/pocket/pocket_celengan_options.dart';
import 'package:fibonanci_app/presentation/screens/wallet/wallet_pockets_view.dart';
import 'package:fibonanci_app/presentation/widgets/profile_avatar.dart';
import 'package:fibonanci_app/presentation/widgets/wallet_card_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const smartChannel = MethodChannel('com.fibonanci.app/smart_input');
  const imagePickerChannel = MethodChannel('plugins.flutter.io/image_picker');

  tearDown(() {
    SmartInputBridge.resetForTest();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(smartChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(imagePickerChannel, null);
  });

  group('getWalletColor validation', () {
    test('parses valid 6-digit hex and falls back safely for default/invalid inputs', () {
      expect(getWalletColor(0, '#FF5500'), const Color(0xFFFF5500));
      expect(getWalletColor(1, '#00aa99'), const Color(0xFF00AA99));

      final themeFallback = getWalletColor(2);
      for (final invalid in [
        null,
        '',
        '#10B981',
        '#10b981',
        '#FFF',
        '#12345678',
        '#GGGGGG',
        'red',
        '0xFFFF0000',
        '#12345',
      ]) {
        expect(getWalletColor(2, invalid), themeFallback, reason: 'input=$invalid');
      }
    });
  });

  group('SmartInputBridge error granularity and test hooks', () {
    test('resetForTest clears voice and photo overrides', () async {
      SmartInputBridge.testVoiceOverride = () async => 'kopi 20rb';
      SmartInputBridge.testPhotoOcrOverride = (_) async => 'struk 50rb';

      expect(SmartInputBridge.hasVoiceOverride, isTrue);
      expect(SmartInputBridge.hasPhotoOcrOverride, isTrue);
      expect(await SmartInputBridge.invokeVoiceOverride(), 'kopi 20rb');

      SmartInputBridge.resetForTest();
      expect(SmartInputBridge.hasVoiceOverride, isFalse);
      expect(SmartInputBridge.hasPhotoOcrOverride, isFalse);
      expect(await SmartInputBridge.invokeVoiceOverride(), isNull);
    });

    test('startHeadlessListening validates locale and returns granular statuses', () async {
      await expectLater(
        () => SmartInputBridge.startHeadlessListening(onEvent: (_) {}, locale: '  '),
        throwsArgumentError,
      );

      expect(
        await SmartInputBridge.startHeadlessListening(onEvent: (_) {}),
        'MISSING_PLUGIN',
      );

      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(smartChannel, (call) async {
        throw PlatformException(code: 'MIC_BUSY', message: 'busy');
      });
      expect(await SmartInputBridge.startHeadlessListening(onEvent: (_) {}), 'MIC_BUSY');

      messenger.setMockMethodCallHandler(smartChannel, (call) async {
        throw PlatformException(code: '', message: 'unknown');
      });
      expect(await SmartInputBridge.startHeadlessListening(onEvent: (_) {}), 'PLATFORM_ERROR');

      messenger.setMockMethodCallHandler(smartChannel, (call) async => 'STARTED');
      expect(await SmartInputBridge.startHeadlessListening(onEvent: (_) {}), 'STARTED');

      messenger.setMockMethodCallHandler(smartChannel, (call) async => 'PERMISSION_REQUESTED');
      expect(await SmartInputBridge.startHeadlessListening(onEvent: (_) {}), 'PERMISSION_REQUESTED');

      messenger.setMockMethodCallHandler(smartChannel, (call) async => null);
      expect(await SmartInputBridge.startHeadlessListening(onEvent: (_) {}), 'UNAVAILABLE');
    });

    test('capturePhotoAndExtractText returns structured errorCode without leaking exceptions', () async {
      final missingRes = await SmartInputBridge.capturePhotoAndExtractText(fromCamera: true);
      expect(missingRes.ocrText, isNull);
      expect(missingRes.canceled, isFalse);
      expect(missingRes.errorCode, 'plugin_unavailable');

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(imagePickerChannel, (call) async {
        throw PlatformException(code: 'camera_access_denied', message: 'denied');
      });
      final deniedRes = await SmartInputBridge.capturePhotoAndExtractText(fromCamera: true);
      expect(deniedRes.ocrText, isNull);
      expect(deniedRes.canceled, isFalse);
      expect(deniedRes.errorCode, 'camera_access_denied');

      SmartInputBridge.testPhotoOcrOverride = (source) async =>
          source == SmartInputSource.gallery ? 'BCA 100.000' : null;
      final okRes = await SmartInputBridge.capturePhotoAndExtractText(fromCamera: false);
      expect(okRes.ocrText, 'BCA 100.000');
      expect(okRes.canceled, isFalse);
      expect(okRes.errorCode, isNull);
    });
  });

  group('Missing local images render cleanly without sync existsSync crashes', () {
    final now = DateTime(2026, 12, 15);
    final missingPocket = PocketEntry(
      id: 'p_missing',
      name: 'Liburan Jepang',
      type: 'goal',
      currentAmount: 1000000,
      targetAmount: 10000000,
      colorHex: '#3B82F6',
      iconName: 'flag',
      imagePath: '/definitely/nonexistent/pocket_wish.png',
      isSynced: false,
      isDeleted: false,
      createdAt: now,
      updatedAt: now,
      autoSweepSurplus: false,
      reminderEnabled: false,
    );

    testWidgets('ProfileAvatar attaches errorBuilder fallback for missing file', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProfileAvatar(avatarPath: '/definitely/nonexistent/avatar.png', name: 'Budi'),
          ),
        ),
      );
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.errorBuilder, isNotNull);

      final ctx = tester.element(find.byType(Image));
      final fallback = image.errorBuilder!(ctx, Exception('not found'), null);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: fallback)));
      expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    });

    testWidgets('PocketWishImagePicker and PocketWishCoverBanner handle missing paths cleanly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                PocketWishImagePicker(
                  profileId: 'default_profile_1',
                  imagePath: '/definitely/nonexistent/wish.png',
                  onImageChanged: (_) {},
                ),
                PocketWishCoverBanner(pocket: missingPocket),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byIcon(Icons.add_photo_alternate_outlined), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('WalletPocketsView attaches errorBuilder fallback on goal pocket avatar', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                WalletPocketsView(
                  pockets: [missingPocket],
                  totalPocketsAmount: 1000000,
                  transactions: const [],
                  currencyFormatter: NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0),
                ),
              ],
            ),
          ),
        ),
      );
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.errorBuilder, isNotNull);

      final ctx = tester.element(find.byType(Image));
      final fallback = image.errorBuilder!(ctx, Exception('missing'), null);
      expect(fallback, isA<Icon>());
    });
  });
}
