import 'package:flutter/material.dart';

import '../../../domain/services/financial_health_service.dart';
import '../../../domain/services/safe_to_spend_service.dart';
import '../../widgets/common/smooth_page_view.dart';
import '../../widgets/common/status_bar_blur_scroll_host.dart';
import 'financial_health_l10n.dart';
import 'health_audit_actions.dart';
import 'health_audit_animations.dart';
import 'health_audit_palette.dart';
import 'health_balance_split.dart';
import 'health_cardless_metrics.dart';
import 'health_hero_section.dart';
import 'health_score_ribbon.dart';
import 'health_spotlight_slab.dart';
import 'health_sub_route.dart';

export 'health_sub_route.dart';

/// Alive Editorial Financial Health Audit view with inline [SmoothPageView] sub-routes.
class FinancialHealthTab extends StatefulWidget {
  final FinancialHealthReport report;
  final SafeToSpendMetrics? metrics;
  final ScrollController? scrollController;
  final EdgeInsetsGeometry? padding;
  final HealthSubRoute? activeRoute;
  final ValueChanged<HealthSubRoute?>? onNavigate;

  const FinancialHealthTab({
    super.key,
    required this.report,
    this.metrics,
    this.scrollController,
    this.padding,
    this.activeRoute,
    this.onNavigate,
  });

  @override
  State<FinancialHealthTab> createState() => _FinancialHealthTabState();
}

class _FinancialHealthTabState extends State<FinancialHealthTab> {
  late HealthPillarKind _activePillar;
  HealthPillarKind? _selectedPillar;
  bool _expanded = false, _wasSubOpen = false;
  HealthSubRoute? _localRoute, _displayedRoute;
  String _pocketType = 'emergency';
  late final PageController _pageController = PageController(initialPage: _route != null ? 1 : 0);

  HealthSubRoute? get _route => widget.onNavigate != null ? widget.activeRoute : _localRoute;

  @override
  void initState() {
    super.initState();
    _activePillar = HealthPillarKind.weakestOf(widget.report);
    _displayedRoute = _route;
    _wasSubOpen = _route != null;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant FinancialHealthTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _route;
    if (next != null) _displayedRoute = next;
    final isOpen = next != null;
    if (isOpen != _wasSubOpen) {
      _wasSubOpen = isOpen;
      SmoothPageView.animateTo(_pageController, isOpen ? 1 : 0);
    }
  }

  void _openSub(HealthPillarKind kind) {
    FocusManager.instance.primaryFocus?.unfocus();
    final route = HealthAuditActions.routeForPillar(context, kind);
    setState(() {
      _pocketType = kind == HealthPillarKind.savings ? 'savings' : 'emergency';
      _displayedRoute = route;
      if (widget.onNavigate == null) _localRoute = route;
    });
    if (widget.onNavigate != null) {
      widget.onNavigate!(route);
    } else {
      _wasSubOpen = true;
      SmoothPageView.animateTo(_pageController, 1);
    }
  }

  void _closeSub() {
    if (widget.onNavigate != null) {
      widget.onNavigate!(null);
    } else {
      setState(() => _localRoute = null);
      _wasSubOpen = false;
      SmoothPageView.animateTo(_pageController, 0);
    }
  }

  void _toggleHighlight(HealthPillarKind? kind) => setState(() {
    if (kind == null || _selectedPillar == kind) { _selectedPillar = null; }
    else { _selectedPillar = kind; _activePillar = kind; }
  });

  void _selectPillar(HealthPillarKind kind) => setState(() {
    if (_activePillar == kind) { _expanded = !_expanded; }
    else { _activePillar = kind; _expanded = true; }
    _selectedPillar = kind;
  });

  @override
  Widget build(BuildContext context) {
    final localized = FinancialHealthL10n.localize(context, widget.report);
    final palette = HealthAuditPalette.of(warningMode: localized.overallScore < 55);
    final liveMetrics = widget.metrics ?? HealthAuditActions.maybeBloc(context)?.state.metrics;
    final hasEmergencyPocket = HealthAuditActions.findEmergencyPocket(context) != null;
    final topInset = widget.padding is EdgeInsets ? (widget.padding as EdgeInsets).top : 4 + FloatingTopBarInset.topOf(context);
    final bottomInset = widget.padding is EdgeInsets ? (widget.padding as EdgeInsets).bottom : 36.0;
    final sub = _displayedRoute;

    final overview = ListView(
      controller: widget.scrollController,
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.only(top: topInset, bottom: bottomInset),
      children: [
        HealthEntranceReveal(child: HealthHeroSection(report: localized, palette: palette, selectedPillar: _selectedPillar, onSelectPillar: _toggleHighlight)),
        const SizedBox(height: 14),
        HealthEntranceReveal(delay: const Duration(milliseconds: 55), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: HealthScoreRibbon(report: localized, palette: palette, activePillar: _activePillar, selectedPillar: _selectedPillar, onSelectPillar: _toggleHighlight))),
        if (!_expanded) ...[
          const SizedBox(height: 22),
          HealthEntranceReveal(delay: const Duration(milliseconds: 105), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: HealthBalanceSplit(liquidAssets: localized.totalLiquidAssets, pocketReserves: localized.totalPocketsAmount, palette: palette))),
        ],
        const SizedBox(height: 22),
        HealthEntranceReveal(delay: const Duration(milliseconds: 150), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: HealthSpotlightSlab(report: localized, kind: _activePillar, expanded: _expanded, hasEmergencyPocket: hasEmergencyPocket, palette: palette, onToggleExpand: () => setState(() => _expanded = !_expanded), onPrimaryAction: () => _openSub(_activePillar)))),
        const SizedBox(height: 22),
        HealthEntranceReveal(delay: const Duration(milliseconds: 200), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: HealthCardlessMetrics(report: localized, activePillar: _activePillar, metrics: liveMetrics, palette: palette, onSelectPillar: _selectPillar))),
      ],
    );

    return SmoothPageView(
      controller: _pageController,
      children: [
        overview,
        sub == null ? const SizedBox.shrink() : HealthSubPageView(route: sub, initialPocketType: _pocketType, onClose: _closeSub),
      ],
    );
  }
}
