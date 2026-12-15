import 'package:drift/drift.dart' as drift;
import 'package:uuid/uuid.dart';
import '../../domain/services/pocket_ledger_matcher.dart';
import '../../domain/services/split_bill_service.dart';
import '../database/app_database.dart';
import '../../core/native_bridge/notification_bridge.dart';
import 'i_finance_repository.dart';

export 'i_finance_repository.dart';

part 'drift/drift_repo_base.dart';
part 'drift/drift_transaction_repository.dart';
part 'drift/drift_wallet_repository.dart';
part 'drift/drift_subscription_repository.dart';
part 'drift/drift_pocket_repository.dart';
part 'drift/drift_profile_repository.dart';
part 'drift/drift_receivable_repository.dart';

class DriftFinanceRepository extends DriftRepoBase
    with
        DriftTransactionRepository,
        DriftWalletRepository,
        DriftSubscriptionRepository,
        DriftPocketRepository,
        DriftProfileRepository,
        DriftReceivableRepository
    implements FinanceRepository {
  @override
  final AppDatabase db;
  static const _uuid = Uuid();
  @override
  Uuid get uuid => _uuid;

  DriftFinanceRepository(this.db);
}
