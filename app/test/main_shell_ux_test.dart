import 'package:fibonanci_app/core/l10n/locale_notifier.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/screens/main_shell_exit_guard.dart';
import 'package:fibonanci_app/presentation/widgets/common/app_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => MaterialApp(
      locale: const Locale('id'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    );

void main() {
  tearDown(() {
    localeNotifier.value = const Locale('id');
  });

  testWidgets('AppSnackBar.showSuccess invokes onTap when toast card is tapped', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => AppSnackBar.showSuccess(
                context,
                'Notifikasi Otomatis Tercatat!',
                message: 'DANA: -Rp 25.000',
                tag: 'OTO-LOG',
                onTap: () => tapped++,
              ),
              child: const Text('Trigger'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Trigger'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Notifikasi Otomatis Tercatat!'));
    await tester.pump();
    expect(tapped, 1);
  });

  testWidgets('MainShellExitGuard requires two back presses within window and respects suppress', (tester) async {
    var popCount = 0;
    var suppress = true;

    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') popCount++;
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(
      _wrap(
        MainShellExitGuard(
          shouldSuppress: () => suppress,
          child: const Scaffold(body: Text('Root')),
        ),
      ),
    );

    // Suppressed (e.g. Settings sub-route active): no toast, no exit
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(popCount, 0);
    expect(find.text('Tekan kembali sekali lagi untuk keluar'), findsNothing);

    // 1st back press: shows exit warning toast, does not exit
    suppress = false;
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(popCount, 0);
    expect(find.text('Tekan kembali sekali lagi untuk keluar'), findsOneWidget);

    // 2nd back press within 2s: exits app
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(popCount, 1);
  });
}
