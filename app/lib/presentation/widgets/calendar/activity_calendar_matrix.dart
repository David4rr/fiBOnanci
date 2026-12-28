import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../core/storage/daily_budget_snapshot_store.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/calendar/streak_heatmap_builder.dart';
import '../../../domain/services/cashflow_calendar_service.dart';
import '../../../domain/services/daily_pace_calculator.dart';
import '../../theme/app_colors.dart';
import '../common/transaction_window_loader.dart';
import 'activity_calendar_day_cell.dart';
import 'activity_calendar_detail_peek.dart';
import 'activity_calendar_header.dart';
import 'streak_day_peek.dart';
import 'streak_github_heatmap.dart';
import 'streak_hero_and_strip.dart';

class ActivityCalendarMatrix extends StatefulWidget {
  final List<TransactionEntry> allTransactions;
  final List<WalletEntry> wallets;
  final List<CategoryEntry>? categories;
  final List<PocketEntry>? pockets;
  final double dailySafePace;
  final DateTime? trackingStartDate, referenceDate;
  final ValueChanged<TransactionEntry>? onManageTransaction;

  const ActivityCalendarMatrix({
    super.key, required this.allTransactions, required this.wallets, this.categories, this.pockets,
    this.dailySafePace = 0.0, this.trackingStartDate, this.referenceDate, this.onManageTransaction,
  });

  @override
  State<ActivityCalendarMatrix> createState() => _ActivityCalendarMatrixState();
}

class _ActivityCalendarMatrixState extends State<ActivityCalendarMatrix> {
  static const int _centerIndex = 120, _totalMonths = 241;
  late final DateTime _anchorMonth;
  late final PageController _monthPageController;
  late int _selectedMonthIndex, _selectedYear, _selectedMonth, _selectedDay;
  late DateTime _selectedHeatmapDate;
  bool _showMonthView = false;
  int _slideDirection = 1, _monthGen = 0, _hmGen = 0;
  final Map<String, List<TransactionEntry>> _monthCache = {};
  List<TransactionEntry>? _heatmapCache;

  DateTime get _today {
    final l = (widget.referenceDate ?? DateTime.now()).toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  @override
  void initState() {
    super.initState();
    final now = _today;
    _anchorMonth = DateTime(now.year, now.month);
    _selectedMonthIndex = _centerIndex; _selectedYear = now.year; _selectedMonth = now.month; _selectedDay = now.day;
    _selectedHeatmapDate = now;
    _monthPageController = PageController(initialPage: _centerIndex, viewportFraction: 0.42);
    _ensureHeatmapLoaded();
    _ensureMonthLoaded(_selectedYear, _selectedMonth);
  }

  @override
  void didUpdateWidget(covariant ActivityCalendarMatrix oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.allTransactions, widget.allTransactions)) {
      _monthCache.clear(); _heatmapCache = null;
      _ensureHeatmapLoaded();
      _ensureMonthLoaded(_selectedYear, _selectedMonth);
    }
  }

  void _ensureHeatmapLoaded() {
    final state = TransactionWindowLoader.maybeBloc(context)?.state;
    final start = StreakHeatmapBuilder.windowStartFor(_today);
    if (!TransactionWindowLoader.needsOlderRange(state, start)) return;
    final gen = ++_hmGen;
    TransactionWindowLoader.loadRange(context, startInclusive: start, endExclusive: DateTime(_today.year, _today.month, _today.day + 1)).then((rows) {
      if (!mounted || gen != _hmGen || rows == null) return;
      setState(() => _heatmapCache = rows);
    });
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
  void dispose() { _monthPageController.dispose(); super.dispose(); }

  void _onCarouselPageChanged(int index) {
    final now = _today;
    final target = DateTime(_anchorMonth.year, _anchorMonth.month + (index - _centerIndex));
    setState(() {
      _slideDirection = index >= _selectedMonthIndex ? 1 : -1;
      _selectedMonthIndex = index; _selectedYear = target.year; _selectedMonth = target.month;
      _selectedDay = (target.year == now.year && target.month == now.month) ? now.day : 1;
    });
    _ensureMonthLoaded(target.year, target.month);
  }

  @override
  Widget build(BuildContext context) {
    final blocState = TransactionWindowLoader.maybeBloc(context)?.state;
    final opWallets = (blocState == null || blocState.metrics.isAllWallets) ? null : blocState.metrics.selectedWalletIds;
    final snapshots = DailyBudgetSnapshotStore.getSnapshots(blocState?.profile.id);
    final effectivePace = blocState != null
        ? DailyPaceCalculator.resolveTodayDailyLimit(transactions: blocState.transactions, receivables: blocState.receivables, metrics: blocState.metrics)
        : widget.dailySafePace;
    final heatmapReport = StreakHeatmapBuilder.build(
      transactions: _heatmapCache ?? widget.allTransactions, receivables: blocState?.receivables ?? const [],
      dailySafePace: effectivePace, operationalWalletIds: opWallets, dailyPaceSnapshots: snapshots,
      trackingStartDate: widget.trackingStartDate, referenceDate: _today,
    );
    final activeHmDay = heatmapReport.dayAt(_selectedHeatmapDate) ?? heatmapReport.dayAt(_today)!;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        child: _showMonthView
            ? _buildMonthView(context, opWallets, snapshots, effectivePace, blocState?.receivables ?? const [])
            : Column(key: const ValueKey('streak_heatmap_mode'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: 6),
                StreakHeroAndStrip(report: heatmapReport),
                const SizedBox(height: 16),
                StreakGithubHeatmap(report: heatmapReport, selectedDate: activeHmDay.date, onSelectDate: (d) => setState(() => _selectedHeatmapDate = d), onOpenMonthView: () => setState(() => _showMonthView = true)),
                StreakDayPeek(day: activeHmDay, isFirstDayEmpty: heatmapReport.isFirstDayEmpty, wallets: widget.wallets, categories: widget.categories, pockets: widget.pockets, onTapTransaction: widget.onManageTransaction),
              ]),
      ),
    );
  }

  Widget _buildMonthView(BuildContext context, Set<String>? opWallets, Map<DateTime, double>? snapshots, double effectivePace, List<ReceivableEntry> receivables) {
    final l10n = AppL10n.of(context);
    final report = CashflowCalendarService.calculate(
      transactions: _monthCache['$_selectedYear-$_selectedMonth'] ?? widget.allTransactions, receivables: receivables,
      year: _selectedYear, month: _selectedMonth, dailySafePace: effectivePace,
      operationalWalletIds: opWallets, dailyPaceSnapshots: snapshots, trackingStartDate: widget.trackingStartDate, referenceDate: _today,
    );
    final emptyOffset = DateTime(_selectedYear, _selectedMonth, 1).weekday - 1;
    final totalCells = emptyOffset + CashflowCalendarService.getDaysInMonth(_selectedYear, _selectedMonth);
    final activeSummary = report.dailySummaries[_selectedDay];
    return Column(key: const ValueKey('streak_month_mode'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 2),
        child: GestureDetector(
          key: const Key('streak_switch_heatmap_view'),
          onTap: () => setState(() => _showMonthView = false),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(10)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.arrow_back_rounded, size: 13, color: AppColors.textAccent), const SizedBox(width: 4),
              Text(l10n.streakHeatmapTitle, style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.textAccent)),
            ]),
          ),
        ),
      ),
      ActivityCalendarMonthNavigator(controller: _monthPageController, anchorMonth: _anchorMonth, centerIndex: _centerIndex, totalMonths: _totalMonths, selectedIndex: _selectedMonthIndex, onPageChanged: _onCarouselPageChanged),
      const SizedBox(height: 4), const ActivityCalendarWeekdayHeader(), const SizedBox(height: 6),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, anim) {
            final offset = child.key == ValueKey('$_selectedYear-$_selectedMonth') ? Offset(0.08 * _slideDirection, 0) : Offset(-0.08 * _slideDirection, 0);
            return FadeTransition(opacity: anim, child: SlideTransition(position: Tween<Offset>(begin: offset, end: Offset.zero).animate(anim), child: child));
          },
          child: GridView.builder(
            key: ValueKey('$_selectedYear-$_selectedMonth'), shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, crossAxisSpacing: 5, mainAxisSpacing: 5, childAspectRatio: 0.95),
            itemCount: totalCells,
            itemBuilder: (_, idx) {
              if (idx < emptyOffset) return const SizedBox.shrink();
              final day = idx - emptyOffset + 1;
              return ActivityCalendarDayCell(dayNumber: day, summary: report.dailySummaries[day], isSelected: _selectedDay == day, isToday: _today.year == _selectedYear && _today.month == _selectedMonth && _today.day == day, onTap: () => setState(() => _selectedDay = day));
            },
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (activeSummary != null)
        ActivityCalendarDetailPeek(summary: activeSummary, currencyFormatter: AppCurrency.of(context), wallets: widget.wallets, categories: widget.categories, pockets: widget.pockets, onTapTransaction: widget.onManageTransaction),
    ]);
  }
}
