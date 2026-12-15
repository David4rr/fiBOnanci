import 'package:flutter/material.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/cashflow_calendar_service.dart';
import '../common/transaction_window_loader.dart';
import 'activity_calendar_day_cell.dart';
import 'activity_calendar_detail_peek.dart';
import 'activity_calendar_header.dart';

class ActivityCalendarMatrix extends StatefulWidget {
  final List<TransactionEntry> allTransactions;
  final List<WalletEntry> wallets;
  final List<CategoryEntry>? categories;
  final List<PocketEntry>? pockets;
  final double dailySafePace;
  final DateTime? trackingStartDate;
  final ValueChanged<TransactionEntry>? onManageTransaction;

  const ActivityCalendarMatrix({
    super.key,
    required this.allTransactions,
    required this.wallets,
    this.categories,
    this.pockets,
    this.dailySafePace = 0.0,
    this.trackingStartDate,
    this.onManageTransaction,
  });

  @override
  State<ActivityCalendarMatrix> createState() => _ActivityCalendarMatrixState();
}

class _ActivityCalendarMatrixState extends State<ActivityCalendarMatrix> {
  static const int _centerIndex = 120;
  static const int _totalMonths = 241;

  late final DateTime _anchorMonth;
  late final PageController _monthPageController;
  late int _selectedMonthIndex;
  late int _selectedYear;
  late int _selectedMonth;
  late int _selectedDay;
  int _slideDirection = 1;
  int _monthGen = 0;
  final Map<String, List<TransactionEntry>> _monthCache = {};

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _anchorMonth = DateTime(now.year, now.month);
    _selectedMonthIndex = _centerIndex;
    _selectedYear = now.year;
    _selectedMonth = now.month;
    _selectedDay = now.day;
    _monthPageController = PageController(initialPage: _centerIndex, viewportFraction: 0.42);
    _ensureMonthLoaded(_selectedYear, _selectedMonth);
  }

  @override
  void didUpdateWidget(covariant ActivityCalendarMatrix oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.allTransactions, widget.allTransactions)) {
      _monthCache.clear();
      _ensureMonthLoaded(_selectedYear, _selectedMonth);
    }
  }

  void _ensureMonthLoaded(int year, int month) {
    final key = '$year-$month';
    final state = TransactionWindowLoader.maybeBloc(context)?.state;
    final start = DateTime(year, month, 1);
    if (_monthCache.containsKey(key) || !TransactionWindowLoader.needsOlderRange(state, start)) return;
    final gen = ++_monthGen;
    TransactionWindowLoader.loadRange(context, startInclusive: start, endExclusive: DateTime(year, month + 1, 1)).then((rows) {
      if (!mounted || gen != _monthGen || rows == null) return;
      setState(() => _monthCache[key] = rows);
    });
  }

  @override
  void dispose() {
    _monthPageController.dispose();
    super.dispose();
  }

  void _onCarouselPageChanged(int index) {
    final now = DateTime.now();
    final target = DateTime(_anchorMonth.year, _anchorMonth.month + (index - _centerIndex));
    setState(() {
      _slideDirection = index >= _selectedMonthIndex ? 1 : -1;
      _selectedMonthIndex = index;
      _selectedYear = target.year;
      _selectedMonth = target.month;
      _selectedDay = (target.year == now.year && target.month == now.month) ? now.day : 1;
    });
    _ensureMonthLoaded(target.year, target.month);
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter = AppCurrency.of(context);
    final txs = _monthCache['$_selectedYear-$_selectedMonth'] ?? widget.allTransactions;
    final report = CashflowCalendarService.calculate(
      transactions: txs,
      year: _selectedYear,
      month: _selectedMonth,
      dailySafePace: widget.dailySafePace,
      trackingStartDate: widget.trackingStartDate,
    );

    final firstDayOfWeek = DateTime(_selectedYear, _selectedMonth, 1).weekday; // 1 = Mon .. 7 = Sun
    final emptyOffset = firstDayOfWeek - 1;
    final daysInMonth = CashflowCalendarService.getDaysInMonth(_selectedYear, _selectedMonth);
    final totalCells = emptyOffset + daysInMonth;

    final now = DateTime.now();
    final activeSummary = report.dailySummaries[_selectedDay];
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ActivityCalendarMonthNavigator(controller: _monthPageController, anchorMonth: _anchorMonth, centerIndex: _centerIndex, totalMonths: _totalMonths, selectedIndex: _selectedMonthIndex, onPageChanged: _onCarouselPageChanged),
          ActivityCalendarStreakSummaryBar(
            report: report,
            streakOverride: TransactionWindowLoader.maybeBloc(context)?.state.resolvedCurrentStreak,
          ),
          const SizedBox(height: 8),
          const ActivityCalendarWeekdayHeader(),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final isIncoming = child.key == ValueKey('$_selectedYear-$_selectedMonth');
                final offset = isIncoming ? Offset(0.08 * _slideDirection, 0) : Offset(-0.08 * _slideDirection, 0);
                return FadeTransition(opacity: animation, child: SlideTransition(position: Tween<Offset>(begin: offset, end: Offset.zero).animate(animation), child: child));
              },
              child: GridView.builder(
                key: ValueKey('$_selectedYear-$_selectedMonth'), shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, crossAxisSpacing: 5, mainAxisSpacing: 5, childAspectRatio: 0.95),
                itemCount: totalCells,
                itemBuilder: (context, idx) {
                  if (idx < emptyOffset) return const SizedBox.shrink();
                  final dayNumber = idx - emptyOffset + 1;
                  return ActivityCalendarDayCell(
                    dayNumber: dayNumber,
                    summary: report.dailySummaries[dayNumber],
                    isSelected: _selectedDay == dayNumber,
                    isToday: now.year == _selectedYear && now.month == _selectedMonth && now.day == dayNumber,
                    onTap: () => setState(() => _selectedDay = dayNumber),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (activeSummary != null)
            ActivityCalendarDetailPeek(summary: activeSummary, currencyFormatter: currencyFormatter, wallets: widget.wallets, categories: widget.categories, pockets: widget.pockets, onTapTransaction: widget.onManageTransaction),
      ]),
    );
  }
}
