import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/presentation/modals/profile_modal.dart';
import 'package:fibonanci_app/presentation/screens/wallet/wallet_pockets_view.dart';
import 'package:fibonanci_app/presentation/widgets/bento_folder_card.dart';
import 'package:fibonanci_app/presentation/widgets/pocket_card_theme.dart';
import 'package:fibonanci_app/presentation/widgets/profile_avatar.dart';

void main() {
  group('Pocket Color & Profile Modal Morphing Tests', () {
    test('Pocket card theme configuration does not define or use a gradient', () {
      final now = DateTime.now();
      final pocket = PocketEntry(
        id: 'pocket-1',
        name: 'Dana Darurat',
        type: 'emergency',
        currentAmount: 5000000.0,
        targetAmount: 20000000.0,
        colorHex: '#7DF24E',
        iconName: 'shield',
        createdAt: now,
        updatedAt: now,
        isSynced: false,
        isDeleted: false,
        autoSweepSurplus: false,
        reminderEnabled: true,
      );

      final config = PocketCardThemeConfig.resolve(pocket, 0);
      expect(config.backgroundColor, isA<Color>());
      expect(config.backgroundColor.a, equals(1.0));
    });

    testWidgets('WalletPocketsView renders BentoFolderCard without gradient (solid color only)', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime.now();
      final pockets = [
        PocketEntry(
          id: 'p-1',
          name: 'Dana Darurat',
          type: 'emergency',
          currentAmount: 2500000.0,
          targetAmount: 10000000.0,
          colorHex: '#7DF24E',
          iconName: 'shield',
          createdAt: now,
          updatedAt: now,
          isSynced: false,
          isDeleted: false,
          autoSweepSurplus: false,
          reminderEnabled: true,
        ),
      ];

      final currencyFormatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                WalletPocketsView(
                  pockets: pockets,
                  totalPocketsAmount: 2500000.0,
                  transactions: const [],
                  currencyFormatter: currencyFormatter,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bentoCardFinder = find.byType(BentoFolderCard);
      expect(bentoCardFinder, findsOneWidget);

      final bentoCard = tester.widget<BentoFolderCard>(bentoCardFinder);
      expect(bentoCard.gradient, isNull);
      expect(bentoCard.backgroundColor, isNotNull);
    });

    testWidgets('ProfileModal uses morphing for 3-dot menu and inline edit without secondary modals', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase(NativeDatabase.memory());
      final repo = DriftFinanceRepository(db);
      final bloc = FinanceBloc(repository: repo);
      bloc.add(const LoadFinanceData());
      await expectLater(
        bloc.stream,
        emitsThrough(predicate<FinanceState>((s) => s.status == FinanceStatus.success && s.profiles.isNotEmpty)),
      );

      addTearDown(() async {
        await bloc.close();
        await db.close();
      });

      await tester.pumpWidget(
        BlocProvider<FinanceBloc>.value(
          value: bloc,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => ProfileModal.show(context, walletCount: 2, txCount: 5),
                  child: const Text('Open Profile'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open ProfileModal
      await tester.tap(find.text('Open Profile'));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileModal), findsOneWidget);
      expect(find.text('Profil Pengguna'), findsOneWidget);

      // Verify 3-dot button is present
      final dotsFinder = find.byType(ProfileMorphingMenu);
      expect(dotsFinder, findsOneWidget);

      // Tap 3-dot menu
      await tester.tap(dotsFinder);
      await tester.pumpAndSettle();

      // Verify morphing menu opened via OverlayPortal (NOT ModalBottomSheetRoute)
      expect(find.byType(ModalBottomSheetRoute), findsNothing);
      expect(find.text('Menu Profil'), findsOneWidget);
      expect(find.text('Edit Profile'), findsNothing);
      expect(find.text('New Profile'), findsOneWidget);
      expect(find.text('Health Finance Details'), findsOneWidget);
      expect(find.text('Share Profile'), findsOneWidget);

      // Close morphing menu
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      // Tap profile avatar on ProfileHeaderCard to enter Edit Profile tab inline
      await tester.tap(find.byType(ProfileAvatar));
      await tester.pumpAndSettle();

      // Verify NO secondary modal route was pushed
      expect(find.byType(ModalBottomSheetRoute), findsNothing);

      // Verify inline transition to Edit Profile tab
      expect(find.text('Edit Profil'), findsOneWidget);
      expect(find.byType(ProfileEditTab), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Simpan Perubahan'), findsOneWidget);

      // Verify back chevron in ModalHeader
      expect(find.byIcon(Icons.keyboard_arrow_left_rounded), findsOneWidget);

      // Tap back chevron in header to return to summary view inline
      await tester.tap(find.byIcon(Icons.keyboard_arrow_left_rounded));
      await tester.pumpAndSettle();

      // Verify back on Profile summary view
      expect(find.text('Profil Pengguna'), findsOneWidget);
      expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);

      // Tap 3-dot menu again to test Health Finance Details
      await tester.tap(dotsFinder);
      await tester.pumpAndSettle();
      expect(find.text('Health Finance Details'), findsOneWidget);

      // Tap 'Health Finance Details'
      await tester.tap(find.text('Health Finance Details'));
      await tester.pumpAndSettle();

      // Verify NO secondary modal bottom sheet was pushed
      expect(find.byType(ModalBottomSheetRoute), findsNothing);

      // Verify inline transition to Health Details tab
      expect(find.text('Audit Kesehatan Finansial'), findsOneWidget);
      expect(find.byType(FinancialHealthTab), findsOneWidget);
      expect(find.text('Porsi skor dari 4 indikator'), findsOneWidget);
      expect(find.byIcon(Icons.keyboard_arrow_left_rounded), findsOneWidget);

      // Return inline to summary
      await tester.tap(find.byIcon(Icons.keyboard_arrow_left_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Profil Pengguna'), findsOneWidget);

      // Tap SKOR directly on ProfileHeaderCard
      await tester.tap(find.text('SKOR'));
      await tester.pumpAndSettle();
      expect(find.byType(ModalBottomSheetRoute), findsNothing);
      expect(find.text('Audit Kesehatan Finansial'), findsOneWidget);
      expect(find.byType(FinancialHealthTab), findsOneWidget);
    });

    testWidgets('ProfileModal dismisses when dragging down on header/grab handle', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase(NativeDatabase.memory());
      final repo = DriftFinanceRepository(db);
      final bloc = FinanceBloc(repository: repo);
      addTearDown(() async {
        await bloc.close();
        await db.close();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(
            value: bloc,
            child: Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => ProfileModal.show(ctx, walletCount: 1, txCount: 1),
                  child: const Text('Open Profile'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Profil Pengguna'), findsOneWidget);

      // Drag down on header
      await tester.drag(find.text('Profil Pengguna'), const Offset(0, 100));
      await tester.pumpAndSettle();

      expect(find.text('Profil Pengguna'), findsNothing);
      expect(find.text('Open Profile'), findsOneWidget);
    });
  });
}
