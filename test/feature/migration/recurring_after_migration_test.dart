// Transaksi otomatis yang sudah dibukukan versi lama tidak dicatat ulang
// setelah migrasi (bagian 7).
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log_status.dart';
import 'package:ikuyo_finance/features/auto_transaction/repositories/auto_transaction_repository_impl.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_notification_service.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_scheduler.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/repositories/transaction_repository_impl.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

import '../../support/migration_harness.dart';
import '../../support/test_logger.dart';

class _FakeNotif extends Fake implements AutoTransactionNotificationService {
  @override
  Future<void> showExecutionResult(
    AutoTransactionGroup group,
    int success,
    int failure,
    int skipped,
  ) async {}
}

DateTime _day(int offset) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + offset);
}

/// Grup format lama yang menunjuk transaksi [amount]; [loggedToday] berarti
/// versi lama sudah membukukan jadwal hari ini
void _group(
  Store store,
  int amount, {
  required int next,
  required bool loggedToday,
}) {
  final asset = Asset(name: 'Dompet $amount', type: 0, balance: 1000);
  store.box<Asset>().put(asset);
  final template = Transaction(
    amount: amount.toDouble(),
    type: 1,
    transactionDate: DateTime(2026),
  )..asset.target = asset;
  store.box<Transaction>().put(template);
  final group = AutoTransactionGroup(
    name: '$amount',
    scheduleHour: 0,
    startDate: DateTime(2020),
    nextExecutedAt: _day(next),
  );
  store.box<AutoTransactionGroup>().put(group);
  store.box<AutoTransactionItem>().put(
    AutoTransactionItem()
      ..group.target = group
      ..transaction.target = template,
  );
  if (!loggedToday) return;
  store.box<AutoTransactionLog>().put(
    AutoTransactionLog(
      scheduledAt: _day(0),
      executedAt: _day(0),
      status: AutoTransactionLogStatus.success.index,
      successCount: 1,
    )..group.target = group,
  );
}

void main() {
  setUpAll(bootstrapTestLogger);

  test('hanya jadwal yang belum dibukukan versi lama yang dicatat', () async {
    final install = await Install.seeded((store) {
      _group(store, 11, next: 1, loggedToday: true);
      // * Versi lama mati setelah mencatat log, sebelum memajukan jadwal
      _group(store, 22, next: 0, loggedToday: true);
      _group(store, 33, next: 0, loggedToday: false);
    });
    addTearDown(install.delete);
    await install.migrate();
    final storage = ObjectBoxStorage();
    await storage.init(directory: install.database.path);
    addTearDown(storage.close);
    final scheduler = AutoTransactionScheduler(
      repo: AutoTransactionRepositoryImpl(storage),
      transactionRepo: TransactionRepositoryImpl(storage),
      notifService: _FakeNotif(),
    );

    await scheduler.runPendingExecutions();
    await scheduler.runPendingExecutions();

    final booked = storage.box<Transaction>().getAll().skip(3).toList();
    expect([for (final t in booked) t.amountMinor], [33]);
  });
}
