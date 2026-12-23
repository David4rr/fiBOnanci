import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../modals/settle_receivable_sheet.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import '../wallet/pending_receivable_list_tile.dart';

/// Full-screen-capable Split Bill modal sheet with inline [SmoothPageView]
/// settlement transition (no stacked modal sheets).
class SplitReceivablesExpandableSheet extends StatefulWidget {
  const SplitReceivablesExpandableSheet({super.key});

  @override
  State<SplitReceivablesExpandableSheet> createState() => _SplitReceivablesExpandableSheetState();
}

class _SplitReceivablesExpandableSheetState extends State<SplitReceivablesExpandableSheet> {
  final _sheetKey = GlobalKey<ExpandableModalSheetState>();
  final _pageController = PageController();
  ReceivableEntry? _selected;
  ReceivableEntry? _displayed;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _openSettle(ReceivableEntry r) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _selected = r;
      _displayed = r;
    });
    SmoothPageView.animateTo(_pageController, 1);
  }

  void _backToList({bool closeIfEmpty = false, int remainingAfter = 1}) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (closeIfEmpty && remainingAfter <= 1) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _selected = null);
    SmoothPageView.animateTo(_pageController, 0);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isEn = l10n.localeName.startsWith('en');
    final sel = _selected;
    final sub = sel == null
        ? l10n.dashboardSplitSubtitle
        : ((sel.note?.trim().isNotEmpty == true)
            ? '${sel.note} • ${DateFormat('d MMM yyyy', isEn ? 'en_US' : 'id_ID').format(sel.createdAt.toLocal())}'
            : DateFormat('d MMM yyyy', isEn ? 'en_US' : 'id_ID').format(sel.createdAt.toLocal()));

    return PopScope(
      canPop: sel == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selected != null) _backToList();
      },
      child: ExpandableModalSheet(
        key: _sheetKey,
        initialChildSize: 1.0,
        minChildSize: 0.35,
        maxChildSize: 1.0,
        snapSizes: const [1.0],
        safeAreaTop: false,
        backgroundColor: AppColors.canvasBg,
        builder: (ctx, _, _) => BlocBuilder<FinanceBloc, FinanceState>(
          builder: (context, state) => StatusBarBlurScrollHost(
            resetKey: sel?.id ?? 'list',
            estimatedHeaderHeight: 88.0,
            floatingHeader: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: (d) => _sheetKey.currentState?.handleHeaderDragStart(d),
              onVerticalDragUpdate: (d) => _sheetKey.currentState?.handleHeaderDragUpdate(d),
              onVerticalDragEnd: (d) => _sheetKey.currentState?.handleHeaderDragEnd(d),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 24,
                    child: AnimatedOpacity(
                      opacity: sel == null ? 1.0 : 0.0,
                      duration: SmoothPageView.defaultDuration,
                      child: const Center(child: ModalGrabHandle(padding: EdgeInsets.zero)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                    child: ModalHeader(
                      title: sel?.debtorName ?? l10n.dashboardSplitTitle,
                      subtitle: sub,
                      padding: EdgeInsets.zero,
                      closeIcon: sel != null ? Icons.keyboard_arrow_left_rounded : Icons.keyboard_arrow_down_rounded,
                      onClose: sel != null ? _backToList : () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),
            child: Builder(
              builder: (innerCtx) {
                final topInset = FloatingTopBarInset.topOf(innerCtx);
                final bottomPad = 24.0 + MediaQuery.of(innerCtx).viewInsets.bottom;
                final active = _displayed;
                return SmoothPageView(
                  controller: _pageController,
                  children: [
                    ListView(
                      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                      padding: EdgeInsets.fromLTRB(20, 8 + topInset, 20, bottomPad),
                      children: [
                        if (state.pendingReceivables.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            child: CardlessEmptyView(
                              icon: Icons.check_circle_outline_rounded,
                              title: l10n.dashboardSplitTitle,
                              description: l10n.dashboardSplitSubtitle,
                            ),
                          )
                        else
                          for (var i = 0; i < state.pendingReceivables.length; i++) ...[
                            if (i > 0) Divider(height: 1, color: AppColors.dividerSubtle),
                            PendingReceivableListTile(
                              receivable: state.pendingReceivables[i],
                              wallets: state.wallets,
                              onTap: () => _openSettle(state.pendingReceivables[i]),
                            ),
                          ],
                      ],
                    ),
                    active == null
                        ? const SizedBox.shrink()
                        : SingleChildScrollView(
                            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                            padding: EdgeInsets.fromLTRB(20, 12 + topInset, 20, bottomPad),
                            child: SettleReceivableSheet(
                              key: ValueKey('inline_settle_${active.id}'),
                              receivable: active,
                              wallets: state.wallets,
                              isInline: true,
                              onDone: () => _backToList(
                                closeIfEmpty: true,
                                remainingAfter: state.pendingReceivables.length,
                              ),
                            ),
                          ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
