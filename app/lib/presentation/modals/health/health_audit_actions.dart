import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../data/database/app_database.dart';
import 'health_audit_palette.dart';
import 'health_sub_route.dart';

class HealthAuditActions {
  static FinanceBloc? maybeBloc(BuildContext context) {
    try {
      return context.read<FinanceBloc>();
    } catch (_) {
      return null;
    }
  }

  static PocketEntry? findEmergencyPocket(BuildContext context) {
    final bloc = maybeBloc(context);
    if (bloc == null) return null;
    for (final p in bloc.state.pockets) {
      if (!p.isDeleted && p.type == 'emergency') return p;
    }
    return null;
  }

  static HealthSubRoute routeForPillar(BuildContext context, HealthPillarKind kind) => switch (kind) {
    HealthPillarKind.emergency => findEmergencyPocket(context) != null
        ? HealthSubRoute.pocketDetail
        : HealthSubRoute.addPocket,
    HealthPillarKind.commitment => HealthSubRoute.subscriptions,
    HealthPillarKind.savings => HealthSubRoute.addPocket,
    HealthPillarKind.pacing => HealthSubRoute.safeToSpend,
  };
}
