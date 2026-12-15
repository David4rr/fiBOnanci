import 'dart:async';
import '../../domain/services/split_bill_service.dart';

part 'events/transaction_events.dart';
part 'events/subscription_events.dart';
part 'events/wallet_events.dart';
part 'events/pocket_events.dart';
part 'events/profile_events.dart';
part 'events/settings_events.dart';
part 'events/receivable_events.dart';

abstract class FinanceEvent {
  const FinanceEvent();
}

class LoadFinanceData extends FinanceEvent {
  const LoadFinanceData();
}
