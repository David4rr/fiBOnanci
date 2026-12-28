import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/common/common_widgets.dart';
import '../../widgets/inline_cashflow_strip.dart';

class ExpenseHistoryAppBar extends StatelessWidget {
  final double totalFiltered;
  final double? incomeTotal;
  final double? expenseTotal;
  final String? cashflowLabel;
  final bool showBothFlows;
  final NumberFormat currencyFormatter;
  final GestureDragStartCallback? onDragStart;
  final GestureDragUpdateCallback? onDragUpdate;
  final GestureDragEndCallback? onDragEnd;
  final VoidCallback? onDismiss;
  final bool isEditing;
  final bool isCalendarView;
  final bool isIncomeFilter;
  final VoidCallback? onReturnToHistory;
  final VoidCallback? onToggleView;
  final bool isInline;
  final VoidCallback? onEditTransactionClosed;
  final String? customTitle;
  final String? customSubtitle;

  const ExpenseHistoryAppBar({
    super.key,
    required this.totalFiltered,
    this.incomeTotal,
    this.expenseTotal,
    this.cashflowLabel,
    this.showBothFlows = true,
    required this.currencyFormatter,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    this.onDismiss,
    this.isEditing = false,
    this.isCalendarView = false,
    this.isIncomeFilter = false,
    this.isInline = false,
    this.onReturnToHistory,
    this.onToggleView,
    this.onEditTransactionClosed,
    this.customTitle,
    this.customSubtitle,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: onDragStart,
      onVerticalDragUpdate: onDragUpdate,
      onVerticalDragEnd: onDragEnd,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isInline)
            !isEditing
                ? const Padding(
                    padding: EdgeInsets.only(top: 8, bottom: 4),
                    child: Center(child: ModalGrabHandle()),
                  )
                : const SizedBox(height: 16),
          Padding(
            padding: EdgeInsets.fromLTRB(20, isInline ? 2 : 10, 20, isInline ? 6 : 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Builder(builder: (_) {
                    final activeKey = ValueKey('$isEditing|$isCalendarView|$customTitle|$customSubtitle|$isInline');
                    return AnimatedSwitcher(
                      duration: const Duration(milliseconds: 360),
                      transitionBuilder: (child, anim) => SmoothPageView.headerTitleMorph(child, anim, activeKey),
                      layoutBuilder: (currentChild, previousChildren) => Stack(
                        alignment: Alignment.topLeft,
                        children: [...previousChildren, ?currentChild],
                      ),
                      child: Column(
                        key: activeKey,
                        crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!isInline || isEditing)
                          Text(
                            isEditing
                                ? (customTitle ?? AppL10n.of(context).txEditTitle)
                                : (isCalendarView ? AppL10n.of(context).historyTitleCalendar : AppL10n.of(context).historyTitleDefault),
                            style: AppTypography.modalTitle,
                            maxLines: isEditing ? 1 : 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        if (!isInline || isEditing) const SizedBox(height: 4),
                        if (!isEditing && !isCalendarView && incomeTotal != null && expenseTotal != null)
                          InlineCashflowStrip(
                            income: showBothFlows || isIncomeFilter ? incomeTotal! : 0,
                            expense: showBothFlows || !isIncomeFilter ? expenseTotal! : 0,
                            trailingLabel: cashflowLabel,
                            showZero: showBothFlows,
                          )
                        else
                          Text(
                            isEditing
                                ? (customSubtitle ?? AppL10n.of(context).txEditSubDefault)
                                : (isCalendarView
                                    ? AppL10n.of(context).historySubCalendar
                                    : (isIncomeFilter
                                        ? '${AppL10n.of(context).reportIncome}: ${currencyFormatter.format(totalFiltered)}'
                                        : AppL10n.of(context).historySubFiltered(currencyFormatter.format(totalFiltered)))),
                            style: AppTypography.modalSubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                    );
                  }),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isEditing && onToggleView != null)
                      IconButton(
                        key: const Key('expense_history_toggle_calendar_button'),
                        onPressed: onToggleView,
                        tooltip: isCalendarView ? AppL10n.of(context).historyTooltipCard : AppL10n.of(context).historyTooltipCalendar,
                        icon: Icon(
                          isCalendarView ? Icons.view_agenda_outlined : Icons.calendar_month_outlined,
                          color: isCalendarView ? AppColors.textAccent : AppColors.textWhite,
                          size: 22,
                        ),
                      ),
                    if (!isInline || isEditing)
                      IconButton(
                      onPressed: isEditing ? (onReturnToHistory ?? () {}) : (onDismiss ?? () => Navigator.of(context).pop()),
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 320),
                    switchInCurve: Curves.easeInOutCubic,
                    switchOutCurve: Curves.easeInOutCubic,
                    transitionBuilder: (child, anim) {
                      final key = child.key is ValueKey<IconData>
                          ? (child.key as ValueKey<IconData>).value
                          : null;
                      final turnsTween = key == Icons.keyboard_arrow_left_rounded
                          ? Tween<double>(begin: -0.25, end: 0.0)
                          : (key == Icons.keyboard_arrow_down_rounded
                              ? Tween<double>(begin: 0.25, end: 0.0)
                              : Tween<double>(begin: 0.0, end: 0.0));
                      return RotationTransition(
                        turns: anim.drive(turnsTween),
                        child: FadeTransition(opacity: anim, child: child),
                      );
                    },
                    child: Icon(
                      isEditing ? Icons.keyboard_arrow_left_rounded : Icons.keyboard_arrow_down_rounded,
                      key: ValueKey<IconData>(
                        isEditing ? Icons.keyboard_arrow_left_rounded : Icons.keyboard_arrow_down_rounded,
                      ),
                      size: 28,
                      color: AppColors.textWhite,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  ),
);
  }
}
