// Jadwal yang terlewat selama menunggu migrasi (bagian 6).
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_frequency.dart';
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

DateTime _daysAgo(int days) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - days);
}

void _group(Store store, String name, {required int daysBehind}) {
  final asset = Asset(name: 'Dompet $name', type: 0, balance: 1000);
  final food = Category(name: 'Makan $name', type: 1);
  store.box<Asset>().put(asset);
  store.box<Category>().put(food);
  final template = Transaction(amount: 10, transactionDate: DateTime(2026))
    ..asset.target = asset
    ..category.target = food;
  store.box<Transaction>().put(template);
  final group = AutoTransactionGroup(
    name: name,
    frequency: AutoScheduleFrequency.daily.index,
    scheduleHour: 0,
    startDate: DateTime(2020),
    nextExecutedAt: _daysAgo(daysBehind),
  );
  store.box<AutoTransactionGroup>().put(group);
  store.box<AutoTransactionItem>().put(
    AutoTransactionItem()
      ..group.target = group
      ..transaction.target = template
      ..copyTemplate(template),
  );
}

void main() {
  setUpAll(bootstrapTestLogger);

  late Install install;
  ObjectBoxStorage? storage;

  setUp(() async {
    install = await Install.seeded((store) {
      _group(store, 'lama', daysBehind: 20);
      _group(store, 'baru', daysBehind: 2);
    });
    await install.migrate();
  });
  tearDown(() {
    storage?.close();
    storage = null;
    install.delete();
  });

  Future<AutoTransactionScheduler> open() async {
    storage?.close();
    storage = ObjectBoxStorage();
    await storage!.init(directory: install.database.path);
    return AutoTransactionScheduler(
      repo: AutoTransactionRepositoryImpl(storage!),
      transactionRepo: TransactionRepositoryImpl(storage!),
      notifService: _FakeNotif(),
    );
  }

  AutoTransactionGroup group(String name) => storage!
      .box<AutoTransactionGroup>()
      .getAll()
      .singleWhere((g) => g.name == name);

  List<AutoTransactionLog> logs(String name) => storage!
      .box<AutoTransactionLog>()
      .getAll()
      .where((l) => l.group.targetId == group(name).id)
      .toList();

  int booked(String name) => logs(name).fold(0, (s, l) => s + l.successCount);

  test(
    'yang lebih tua dari 7 hari menunggu, juga setelah dibuka lagi',
    () async {
      var scheduler = await open();
      expect(group('lama').missedPending, isTrue);
      expect(group('baru').missedPending, isNot(true));

      await scheduler.runPendingExecutions();

      expect(logs('lama'), isEmpty);
      expect(booked('baru'), 3);

      scheduler = await open();
      await scheduler.runPendingExecutions();
      expect(group('lama').missedPending, isTrue);
      expect(logs('lama'), isEmpty);
      expect(missedTicks(group('lama')), hasLength(14));
    },
  );

  test('"catat" membukukan setiap jadwal sekali', () async {
    final scheduler = await open();

    expect(
      await scheduler.resolveMissed(group('lama').ulid, record: true),
      isTrue,
    );
    expect(
      await scheduler.resolveMissed(group('lama').ulid, record: true),
      isFalse,
    );
    await scheduler.runPendingExecutions();

    expect(group('lama').missedPending, isFalse);
    expect(booked('lama'), 21);
    final dates = logs('lama').map((l) => l.scheduledAt).toSet();
    expect(dates, hasLength(21));
  });

  test('"lewati" mencatat log tanpa transaksi', () async {
    final scheduler = await open();
    final before = storage!.box<Transaction>().count();

    expect(
      await scheduler.resolveMissed(group('lama').ulid, record: false),
      isTrue,
    );

    final skipped = logs(
      'lama',
    ).where((l) => l.logStatus == AutoTransactionLogStatus.skipped);
    expect(skipped, hasLength(14));
    // * Yang dibukukan hanya jadwal 7 hari terakhir (juga dari grup lain)
    expect(booked('lama'), 7);
    expect(storage!.box<Transaction>().count() - before, 7 + 3);
  });

  test('jadwal tidak bisa diubah sebelum dipilih', () async {
    await open();
    final repo = AutoTransactionRepositoryImpl(storage!);

    final off = await repo
        .toggleGroup(ulid: group('lama').ulid, isActive: false)
        .run();

    expect(off.isLeft(), isTrue);
    expect(group('lama').isActive, isTrue);
  });
}
