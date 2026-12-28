import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../bloc/finance/finance_bloc.dart';
import '../../core/formatters/app_currency.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/cashflow_analytics_service.dart';
import '../widgets/calendar/activity_calendar_matrix.dart';
import '../widgets/common/common_widgets.dart';
import '../widgets/inline_cashflow_strip.dart';
import '../widgets/transaction_detail_modal.dart';
import 'history/daily_calendar_bar.dart';
import 'history/expense_history_deck_tab.dart';
import 'history/expense_history_app_bar.dart';
import 'history/history_window_scope.dart';
export 'history/daily_calendar_bar.dart';
export 'history/expense_history_deck_tab.dart';
export 'history/expense_history_app_bar.dart';

class ExpenseHistoryScreen extends StatefulWidget {
  final List<TransactionEntry> allTransactions;
  final List<WalletEntry> wallets;
  final double initialChildSize;
  final DateTimeRange? initialDateRange;
  final bool isInline;

  const ExpenseHistoryScreen({super.key, required this.allTransactions, required this.wallets, this.initialChildSize = 1.0, this.initialDateRange, this.isInline = false});
  static Future<void> show(
    BuildContext context, {
    required List<TransactionEntry> allTransactions,
    required List<WalletEntry> wallets,
    double initialChildSize = 1.0,
    DateTimeRange? initialDateRange,
    Widget Function(BuildContext)? builder,
  }) {
    return Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        opaque: false, barrierDismissible: true, barrierColor: Colors.black.withValues(alpha: 0.65),
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (ctx, a1, a2) => builder?.call(ctx) ?? ExpenseHistoryScreen(allTransactions: allTransactions, wallets: wallets, initialChildSize: initialChildSize, initialDateRange: initialDateRange),
        transitionsBuilder: (ctx, a1, a2, child) {
          final c = CurvedAnimation(parent: a1, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
          return SlideTransition(
            position: Tween<Offset>(begin: const Offset(0.0, 0.08), end: Offset.zero).animate(c),
            child: FadeTransition(opacity: Tween<double>(begin: 0.0, end: 1.0).animate(c), child: child),
          );
        },
      ),
    );
  }

  @override
  State<ExpenseHistoryScreen> createState() => _ExpenseHistoryScreenState();
}

class _ExpenseHistoryScreenState extends State<ExpenseHistoryScreen> {
  final _sheetKey = GlobalKey<ExpandableModalSheetState>();
  final _searchController = TextEditingController();
  final _dayScrollController = ScrollController(initialScrollOffset: 999999.0);
  late final PageController _pageController;
  String _searchQuery = '';
  String _typeFilter = 'all';
  String? _walletFilter;
  DateTimeRange? _dateRange;
  int? _selectedDayIndex;
  int _currentTab = 0;
  bool _isCalendarView = false;
  TransactionEntry? _selectedTransaction;
  @override
  void initState() {
    super.initState();
    _dateRange = widget.initialDateRange;
    _pageController = PageController(initialPage: 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_dayScrollController.hasClients) _dayScrollController.jumpTo(_dayScrollController.position.maxScrollExtent);
    });
  }

  @override
  void dispose() {
    _pageController.dispose(); _searchController.dispose(); _dayScrollController.dispose(); super.dispose();
  }

  void _goToEditTx(TransactionEntry tx) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() { _selectedTransaction = tx; _currentTab = 1; });
    SmoothPageView.animateTo(_pageController, 1);
  }

  void _goToHistory() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _currentTab = 0);
    SmoothPageView.animateTo(_pageController, 0);
  }
  @override
  Widget build(BuildContext context) {
    final currencyFormatter = AppCurrency.of(context);
    final blocState = context.watch<FinanceBloc?>()?.state;
    final liveWallets = (blocState != null && blocState.wallets.isNotEmpty) ? blocState.wallets : widget.wallets;
    return HistoryWindowScope(initialTransactions: widget.allTransactions, dateRange: _dateRange, isSearching: _searchQuery.isNotEmpty, builder: (ctx, liveTxs) {
    final scopedTxs = _dateRange == null ? liveTxs : liveTxs.where((t) { final d = t.transactionDate.toLocal(); return !d.isBefore(_dateRange!.start) && !d.isAfter(_dateRange!.end); }).toList();
    final filtered = CashflowAnalyticsService.filterTransactions(
      transactions: scopedTxs, wallets: liveWallets, query: _searchQuery, typeFilter: _typeFilter, walletFilter: _walletFilter,
    );
    final dayGroups = DailyDateHelper.groupByDay(filtered);
    final sortedDays = DailyDateHelper.getAllDateKeys(dayGroups);
    final safeIndex = _selectedDayIndex != null && _selectedDayIndex! >= 0 && _selectedDayIndex! < sortedDays.length
        ? _selectedDayIndex!
        : (sortedDays.isNotEmpty ? sortedDays.length - 1 : 0);
    final currentDayKey = sortedDays.isNotEmpty ? sortedDays[safeIndex] : '';
    final currentDayTxs = sortedDays.isNotEmpty ? (dayGroups[currentDayKey] ?? const []) : <TransactionEntry>[];
    final isIncome = _typeFilter == 'income';
    final isFiltering = _searchQuery.isNotEmpty || _typeFilter != 'all' || _walletFilter != null || _dateRange != null;
    final isEmptyDay = !isFiltering && currentDayTxs.isEmpty && currentDayKey.isNotEmpty;
    final parts = isEmptyDay ? currentDayKey.split('-') : const <String>[];
    final monthYear = parts.length == 3 ? (int.tryParse(parts[0]), int.tryParse(parts[1])) : (null, null);
    final activeTxs = isFiltering
        ? filtered
        : (isEmptyDay && monthYear.$1 != null && monthYear.$2 != null
            ? filtered.where((t) { final d = t.transactionDate.toLocal(); return d.year == monthYear.$1 && d.month == monthYear.$2; }).toList()
            : currentDayTxs);
    final cashflowLabel = (isEmptyDay && monthYear.$1 != null && monthYear.$2 != null)
        ? DateFormat('MMM yyyy', Localizations.localeOf(context).languageCode == 'en' ? 'en_US' : 'id_ID').format(DateTime(monthYear.$1!, monthYear.$2!))
        : null;
    final totalFiltered = activeTxs.where((t) => isIncome ? t.type == 'income' : t.type == 'expense').fold(0.0, (s, t) => s + t.amount);
    final headerTotals = InlineCashflowTotals.fromTransactions(activeTxs, receivables: blocState?.receivables ?? const [], walletId: _walletFilter);

    Widget buildInner(ScrollController? scrollController) => Column(children: [
            ExpenseHistoryAppBar(
              totalFiltered: totalFiltered,
              incomeTotal: _typeFilter == 'expense' ? 0 : headerTotals.income,
              expenseTotal: _typeFilter == 'income' ? 0 : headerTotals.expense,
              cashflowLabel: cashflowLabel,
              showBothFlows: _typeFilter == 'all',
              currencyFormatter: currencyFormatter,
              isEditing: _currentTab != 0, isCalendarView: _isCalendarView, isIncomeFilter: isIncome, isInline: widget.isInline,
              onToggleView: () => setState(() => _isCalendarView = !_isCalendarView), onReturnToHistory: _goToHistory,
              customTitle: _currentTab != 0 ? AppL10n.of(ctx).txEditTitle : null,
              customSubtitle: _currentTab != 0 ? (_selectedTransaction?.notes?.isNotEmpty == true ? _selectedTransaction!.notes! : AppL10n.of(ctx).txEditSubDefault) : null,
              onDragStart: widget.isInline ? null : (d) => _sheetKey.currentState?.handleHeaderDragStart(d),
              onDragUpdate: widget.isInline ? null : (d) => _sheetKey.currentState?.handleHeaderDragUpdate(d),
              onDragEnd: widget.isInline ? null : (d) => _sheetKey.currentState?.handleHeaderDragEnd(d),
            ),
            Expanded(
              child: StatusBarBlurScrollHost(
                resetKey: '$_currentTab|$_isCalendarView',
                allowZeroTopPadding: true,
                extraBlurFadeHeight: 26.0,
                child: SmoothPageView(
                  controller: _pageController,
                  children: [
                    _isCalendarView
                        ? ActivityCalendarMatrix(
                            allTransactions: liveTxs, wallets: liveWallets, categories: blocState?.categories, pockets: blocState?.pockets,
                            dailySafePace: blocState?.metrics.safeToSpendDaily ?? 0.0, trackingStartDate: blocState?.activeProfile?.createdAt, onManageTransaction: _goToEditTx,
                          )
                        : ExpenseHistoryDeckTab(
                            searchController: _searchController, searchQuery: _searchQuery, typeFilter: _typeFilter, walletFilter: _walletFilter,
                            wallets: liveWallets, allTransactions: liveTxs, filtered: filtered, sortedDays: sortedDays,
                            selectedDayIndex: safeIndex, currentDayKey: currentDayKey, currentDayTxs: currentDayTxs, dayGroups: dayGroups,
                            dayScrollController: _dayScrollController, isFiltering: isFiltering,
                            categories: blocState?.categories, pockets: blocState?.pockets, receivables: blocState?.receivables ?? const [],
                            onSearchChanged: (q) => setState(() => _searchQuery = q.trim().toLowerCase()),
                            onClearSearch: () => setState(() => _searchQuery = ''),
                            onFilterApplied: (t, w) => setState(() { _typeFilter = t; _walletFilter = w; _selectedDayIndex = null; }),
                            onClearTypeFilter: () => setState(() => _typeFilter = 'all'), onClearWalletFilter: () => setState(() => _walletFilter = null),
                            dateRangeLabel: ExpenseHistoryDeckTab.formatDateRange(_dateRange, Localizations.localeOf(context).languageCode),
                            onClearDateRange: () => setState(() => _dateRange = null), onDaySelected: (idx) => setState(() => _selectedDayIndex = idx),
                            onManageTransaction: _goToEditTx, sheetKey: widget.isInline ? null : _sheetKey,
                          ),
                    _selectedTransaction != null
                        ? TransactionDetailModal(transaction: _selectedTransaction!, isInline: true, onClose: _goToHistory, onSaved: _goToHistory, onDeleted: _goToHistory)
                        : const SizedBox.shrink(),
                  ],
                ),
              ),
            ),
          ]);
    if (widget.isInline) {
      final topInset = FloatingTopBarInset.topOf(context);
      return topInset > 0 ? Padding(padding: EdgeInsets.only(top: topInset), child: buildInner(null)) : buildInner(null);
    }
    return ExpandableModalSheet(
      key: _sheetKey, initialChildSize: widget.initialChildSize, minChildSize: 0.25, maxChildSize: 1.0, snapSizes: [widget.initialChildSize, 1.0],
      builder: (ctx, sc, _) => buildInner(sc),
    );
    });
  }
}
