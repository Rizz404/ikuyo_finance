// Grup harian pukul 00:00 untuk test jadwal otomatis, dan penjadwalnya.
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart' show TaskEither;
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/core/utils/local_time.dart';
import 'package:ikuyo_finance/core/wrapper/failure.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log_status.dart';
import 'package:ikuyo_finance/features/auto_transaction/repositories/auto_transaction_repository_impl.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_notification_service.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_scheduler.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/repositories/transaction_repository_impl.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

class _FakeNotif extends Fake implements AutoTransactionNotificationService {
  @override
  Future<void> showExecutionResult(
    AutoTransactionGroup group,
    int success,
    int failure,
    int skipped,
  ) async {}
}

/// Menjalankan [onCommit] sekali, tepat sebelum jadwal pertama ditulis
class BeforeCommit extends AutoTransactionRepositoryImpl {
  BeforeCommit(super.storage, this.onCommit);
  void Function()? onCommit;

  @override
  TaskEither<Failure, List<AutoTransactionLog>?> commitTick({
    required String ulid,
    required DateTime? expected,
    required DateTime next,
    bool allowPaused = false,
    bool missed = false,
    required List<AutoTransactionLog> Function(AutoTransactionGroup group) book,
  }) {
    final run = onCommit;
    onCommit = null;
    run?.call();
    return super.commitTick(
      ulid: ulid,
      expected: expected,
      next: next,
      allowPaused: allowPaused,
      missed: missed,
      book: book,
    );
  }
}

/// Pukul 00:00, [offset] hari dari sekarang
DateTime day(int offset) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + offset);
}

List<DateTime> days(int from, int to) => [
  for (var offset = from; offset <= to; offset++) day(offset),
];

AutoTransactionScheduler schedulerOf(
  ObjectBoxStorage storage, [
  AutoTransactionRepositoryImpl? repo,
]) => AutoTransactionScheduler(
  repo: repo ?? AutoTransactionRepositoryImpl(storage),
  transactionRepo: TransactionRepositoryImpl(storage),
  notifService: _FakeNotif(),
);

/// Jadwal berikutnya [next] hari dari sekarang; [complete] false berarti
/// itemnya kosong dan nonaktif, seperti item lama tanpa template
void seedDaily(
  Store store, {
  required int next,
  int? pauseStart,
  int? pauseEnd,
  bool complete = true,
}) {
  CurrencyMigrationService(
    ObjectBoxStorage.wrap(store),
  ).markStoredCurrency(CurrencyCode.idr);
  final asset = Asset(
    name: 'Dompet',
    type: 0,
    openingBalanceMinor: 1000,
    currency: 'idr',
  );
  final food = Category(name: 'Makan', type: 1);
  store.box<Asset>().put(asset);
  store.box<Category>().put(food);
  final group = AutoTransactionGroup(
    name: 'Harian',
    scheduleHour: 0,
    startDate: DateTime(2020),
    nextExecutedAt: day(next),
    nextScheduledFor: localMinute(day(next)),
    effectiveFrom: '2020-01-01T00:00',
    isPaused: pauseStart != null,
    pauseStartAt: pauseStart == null ? null : day(pauseStart),
    pauseEndAt: pauseEnd == null ? null : day(pauseEnd),
  );
  store.box<AutoTransactionGroup>().put(group);
  final item = AutoTransactionItem(isActive: false)..group.target = group;
  store.box<AutoTransactionItem>().put(item);
  if (complete) completeItem(store);
}

/// Melengkapi dan mengaktifkan item terakhir
void completeItem(Store store) {
  final box = store.box<AutoTransactionItem>();
  box.put(
    box.getAll().last
      ..type = 1
      ..amountMinor = 10
      ..isActive = true
      ..asset.target = store.box<Asset>().getAll().last
      ..category.target = store.box<Category>().getAll().last,
  );
}

/// Grup yang sama dalam format lama
void seedLegacyDaily(Store store, {required int next}) {
  final asset = Asset(name: 'Dompet', type: 0, balance: 1000);
  final food = Category(name: 'Makan', type: 1);
  store.box<Asset>().put(asset);
  store.box<Category>().put(food);
  final template =
      Transaction(amount: 10, type: 1, transactionDate: DateTime(2026))
        ..asset.target = asset
        ..category.target = food;
  store.box<Transaction>().put(template);
  final group = AutoTransactionGroup(
    name: 'Harian',
    scheduleHour: 0,
    startDate: DateTime(2020),
    nextExecutedAt: day(next),
  );
  store.box<AutoTransactionGroup>().put(group);
  store.box<AutoTransactionItem>().put(
    AutoTransactionItem()
      ..group.target = group
      ..transaction.target = template,
  );
}

AutoTransactionGroup onlyGroup(ObjectBoxStorage storage) =>
    storage.box<AutoTransactionGroup>().getAll().single;

/// Tanggal transaksi yang dibukukan penjadwal
List<DateTime> bookedDates(ObjectBoxStorage storage) => [
  for (final t in storage.box<Transaction>().getAll())
    if (t.recurringItemUlid != null) t.transactionDate!,
];

int logCount(ObjectBoxStorage storage, AutoTransactionLogStatus status) =>
    storage
        .box<AutoTransactionLog>()
        .getAll()
        .where((l) => l.logStatus == status)
        .length;
