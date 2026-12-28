import 'package:fibonanci_app/core/smart_input/smart_input_bridge.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/widgets/common/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = MethodChannel('com.fibonanci.app/smart_input');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    SmartInputBridge.resetForTest();
  });

  Widget wrap(Widget child, {Locale locale = const Locale('id')}) => MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Center(child: child)),
      );

  Future<void> emitSpeech(Map<String, dynamic> event) async {
    final data = const StandardMethodCodec().encodeMethodCall(
      MethodCall('onSpeechEvent', event),
    );
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(channel.name, data, (_) {});
  }

  group('NoteVoiceMicButton.composeNoteText', () {
    test('appends cleanly without extra or missing spaces', () {
      expect(NoteVoiceMicButton.composeNoteText('', 'Kopi susu'), 'Kopi susu');
      expect(NoteVoiceMicButton.composeNoteText('Makan siang', 'sama Budi'), 'Makan siang sama Budi');
      expect(NoteVoiceMicButton.composeNoteText('Makan siang   ', '  sama Budi  '), 'Makan siang sama Budi');
      expect(NoteVoiceMicButton.composeNoteText('Makan siang', '   '), 'Makan siang');
      expect(NoteVoiceMicButton.composeNoteText('', '   '), '');
    });
  });

  group('NoteVoiceMicButton widget behavior', () {
    testWidgets('streams partial results without duplicating words and commits final text', (tester) async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'startListening') return 'STARTED';
        return true;
      });

      final controller = TextEditingController(text: 'Makan siang');
      addTearDown(controller.dispose);

      await tester.pumpWidget(wrap(
        AppTextField(
          controller: controller,
          hintText: 'Catatan (Opsional)',
          suffixIcon: NoteVoiceMicButton(controller: controller),
        ),
      ));

      await tester.tap(find.byIcon(Icons.mic_none_rounded));
      await tester.pump();

      expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget);
      expect(calls.first.method, 'startListening');
      expect(calls.first.arguments, {'locale': 'id-ID'});

      await emitSpeech({'type': 'partial', 'text': 'bareng'});
      await tester.pump();
      expect(controller.text, 'Makan siang bareng');

      await emitSpeech({'type': 'partial', 'text': 'bareng Budi'});
      await tester.pump();
      expect(controller.text, 'Makan siang bareng Budi');

      await emitSpeech({'type': 'final', 'text': 'bareng Budi di warteg'});
      await tester.pump();
      expect(controller.text, 'Makan siang bareng Budi di warteg');
      expect(controller.selection.baseOffset, controller.text.length);
      expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);
    });

    testWidgets('uses en-US locale when app locale is English and supports second-tap stop', (tester) async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'startListening' ? 'STARTED' : true;
      });

      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(wrap(
        NoteVoiceMicButton(controller: controller),
        locale: const Locale('en'),
      ));

      await tester.tap(find.byIcon(Icons.mic_none_rounded));
      await tester.pump();
      expect(calls.last.arguments, {'locale': 'en-US'});

      await tester.tap(find.byIcon(Icons.graphic_eq_rounded));
      await tester.pump();
      expect(calls.last.method, 'stopListening');
    });

    testWidgets('appends text via voice override hook', (tester) async {
      SmartInputBridge.testVoiceOverride = () async => 'kopi gula aren';
      final controller = TextEditingController(text: 'Sarapan');
      addTearDown(controller.dispose);

      await tester.pumpWidget(wrap(NoteVoiceMicButton(controller: controller)));
      await tester.tap(find.byIcon(Icons.mic_none_rounded));
      await tester.pumpAndSettle();

      expect(controller.text, 'Sarapan kopi gula aren');
      expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);
    });

    testWidgets('reverts quietly on silence error codes 6 and 7', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        return call.method == 'startListening' ? 'STARTED' : true;
      });

      final controller = TextEditingController(text: 'Tetap');
      addTearDown(controller.dispose);

      await tester.pumpWidget(wrap(NoteVoiceMicButton(controller: controller)));
      await tester.tap(find.byIcon(Icons.mic_none_rounded));
      await tester.pump();
      await emitSpeech({'type': 'error', 'code': 7});
      await tester.pumpAndSettle();

      expect(controller.text, 'Tetap');
      expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);
      expect(find.text('Input suara tidak tersedia'), findsNothing);
    });

    testWidgets('shows warning snackbar on unavailable plugin and permission denial', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'startListening') return 'MISSING_PLUGIN';
        return true;
      });

      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(wrap(NoteVoiceMicButton(controller: controller)));
      await tester.tap(find.byIcon(Icons.mic_none_rounded));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);
      expect(find.text('Input suara tidak tersedia'), findsOneWidget);
      expect(find.text('Fitur ini belum tersedia di perangkat ini.'), findsOneWidget);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'startListening') return 'PERMISSION_REQUESTED';
        return true;
      });

      await tester.tap(find.byIcon(Icons.mic_none_rounded));
      await tester.pump();
      expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget);

      await emitSpeech({'type': 'error', 'reason': 'permission_denied'});
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);
      expect(find.text('Izinkan akses mikrofon untuk mendikte catatan.'), findsOneWidget);
    });

    testWidgets('starting a second button deactivates the first without canceling the new session', (tester) async {
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return call.method == 'startListening' ? 'STARTED' : true;
      });

      final c1 = TextEditingController();
      final c2 = TextEditingController();
      addTearDown(c1.dispose);
      addTearDown(c2.dispose);

      await tester.pumpWidget(wrap(Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          NoteVoiceMicButton(key: const Key('mic_1'), controller: c1),
          NoteVoiceMicButton(key: const Key('mic_2'), controller: c2),
        ],
      )));

      await tester.tap(find.byKey(const Key('mic_1')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('mic_2')));
      await tester.pump();

      expect(find.descendant(of: find.byKey(const Key('mic_1')), matching: find.byIcon(Icons.mic_none_rounded)), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('mic_2')), matching: find.byIcon(Icons.graphic_eq_rounded)), findsOneWidget);

      await emitSpeech({'type': 'final', 'text': 'catatan dua'});
      await tester.pump();
      expect(c1.text, isEmpty);
      expect(c2.text, 'catatan dua');
      expect(calls.where((m) => m == 'cancelListening'), isEmpty);
    });
  });
}
