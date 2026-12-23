import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../modals/report/financial_report_tab.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'split_receivables_sheet.dart';

/// Opens the Financial Report full-screen using the app's reusable [ExpandableModalSheet]
/// pattern (matching ExpenseHistory, WalletDetail, and SubscriptionDetail).
Future<void> showDashboardReportSheet(
  BuildContext context, {
  ReportFlowType initialFlowType = ReportFlowType.expense,
}) {
  final bloc = context.read<FinanceBloc>();
  return Navigator.of(context).push<void>(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      barrierLabel: 'Tutup',
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, _) => BlocProvider.value(
        value: bloc,
        child: _DashboardReportExpandableSheet(initialFlowType: initialFlowType),
      ),
      transitionsBuilder: (ctx, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: const Cubic(0.16, 1.0, 0.3, 1.0),
          reverseCurve: Curves.easeOut,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0.0, 0.08), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

class _DashboardReportExpandableSheet extends StatefulWidget {
  final ReportFlowType initialFlowType;
  const _DashboardReportExpandableSheet({required this.initialFlowType});

  @override
  State<_DashboardReportExpandableSheet> createState() => _DashboardReportExpandableSheetState();
}

class _DashboardReportExpandableSheetState extends State<_DashboardReportExpandableSheet> {
  final _sheetKey = GlobalKey<ExpandableModalSheetState>();
  ReportSubRoute? _route;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return PopScope(
      canPop: _route == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _route != null) setState(() => _route = null);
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
            resetKey: '$_route',
            estimatedHeaderHeight: 88.0,
            floatingHeader: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: (d) => _sheetKey.currentState?.handleHeaderDragStart(d),
              onVerticalDragUpdate: (d) => _sheetKey.currentState?.handleHeaderDragUpdate(d),
              onVerticalDragEnd: (d) => _sheetKey.currentState?.handleHeaderDragEnd(d),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ModalGrabHandle(padding: EdgeInsets.only(top: 10, bottom: 4)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                    child: ModalHeader(
                      title: _route?.localizedTitle(l10n) ?? l10n.financialReportTitle,
                      subtitle: _route?.localizedSubtitle(l10n) ?? l10n.financialReportSubtitle,
                      padding: EdgeInsets.zero,
                      closeIcon: _route != null ? Icons.keyboard_arrow_left_rounded : Icons.keyboard_arrow_down_rounded,
                      onClose: () {
                        if (_route != null) {
                          setState(() => _route = null);
                        } else {
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
            child: FinancialReportTab(
              state: state,
              initialFlowType: widget.initialFlowType,
              activeRoute: _route,
              onNavigate: (r) => setState(() => _route = r),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the full-screen Split Bill sheet with inline settlement (no stacked modal).
Future<void> showSplitReceivablesSheet(BuildContext context) {
  final bloc = context.read<FinanceBloc>();
  return Navigator.of(context).push<void>(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      barrierLabel: 'Tutup',
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, _) => BlocProvider.value(
        value: bloc,
        child: const SplitReceivablesExpandableSheet(),
      ),
      transitionsBuilder: (ctx, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: const Cubic(0.16, 1.0, 0.3, 1.0),
          reverseCurve: Curves.easeOut,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0.0, 0.08), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}
