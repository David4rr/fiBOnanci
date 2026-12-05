import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fibonanci_app/presentation/modals/pocket/isometric_vault_lottie.dart';
import 'package:lottie/lottie.dart';

void main() {
  testWidgets('IsometricVaultLottieCard animates real-time progress with Lottie asset', (tester) async {
    double progress = 0.25;
    late StateSetter setHostState;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return IsometricVaultLottieCard(
                progress: progress,
                accentColor: const Color(0xFFD4F442),
                isGoalReached: progress >= 1.0,
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Lottie), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);

    setHostState(() => progress = 1.0);
    await tester.pumpAndSettle();

    expect(find.text('100%'), findsOneWidget);
    expect(find.text('Target Impian Tercapai'), findsOneWidget);
  });
}
