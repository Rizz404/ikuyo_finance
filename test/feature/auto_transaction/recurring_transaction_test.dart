// Bagian 7: item otomatis menyimpan isinya sendiri, dan jadwal dibukukan dengan
// ID tetap sesuai api-sync.md.
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/id/entity_id.dart';
import 'package:ikuyo_finance/core/utils/local_time.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/asset/repositories/asset_repository_impl.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_item_template.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_calculator.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_frequency.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log_status.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/create_auto_item_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/update_auto_group_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/repositories/auto_transaction_repository_impl.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_notification_service.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_scheduler.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/category/models/update_category_params.dart';
import 'package:ikuyo_finance/features/category/repositories/category_repository_impl.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/models/update_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/repositories/transaction_repository_impl.dart';

import '../../support/fake_app_file_storage.dart';
import '../../support/item_template.dart';
import '../../support/objectbox_test_store.dart';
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

String _slot(int offset) => localMinute(_day(offset));

void main() {
  setUpAll(bootstrapTestLogger);

  late ObjectBoxTestStore store;
  late AutoTransactionRepositoryImpl repo;
  late TransactionRepositoryImpl transactions;
  late Asset asset;
  late Category food;
  late Transaction source;
  late AutoTransactionGroup group;
  late AutoTransactionItem item;

  Future<void> run() => AutoTransactionScheduler(
    repo: repo,
    transactionRepo: transactions,
    notifService: _FakeNotif(),
  ).runPendingExecutions();

  AutoTransactionGroup reload() =>
      store.storage.box<AutoTransactionGroup>().get(group.id)!;
  AutoTransactionItem reloadItem() =>
      store.storage.box<AutoTransactionItem>().get(item.id)!;
  List<AutoTransactionLog> logs() =>
      store.storage.box<AutoTransactionLog>().getAll();

  /// Transaksi otomatis, termasuk yang sudah dihapus
  List<Transaction> booked() => store.storage
      .box<Transaction>()
      .getAll()
      .where((t) => t.id != source.id)
      .toList();

  /// Menunjuk jadwal pukul 00:00 pada [offset] hari dari sekarang
  void pointAt(int offset, {DateTime? instant, bool withText = true}) {
    store.storage.box<AutoTransactionGroup>().put(
      reload()
        ..nextExecutedAt = instant ?? _day(offset)
        ..nextScheduledFor = withText ? _slot(offset) : null,
    );
  }

  setUp(() async {
    store = await ObjectBoxTestStore.open();
    repo = AutoTransactionRepositoryImpl(store.storage);
    transactions = TransactionRepositoryImpl(store.storage);
    asset = Asset(name: 'Dompet', type: 0, openingBalanceMinor: 1000);
    store.storage.box<Asset>().put(asset);
    food = Category(name: 'Makan', type: CategoryType.expense.index);
    store.storage.box<Category>().put(food);
    source =
        Transaction(
            amountMinor: 25,
            type: CategoryType.expense.index,
            description: 'Makan siang',
            transactionDate: DateTime(2026, 1, 1),
          )
          ..asset.target = asset
          ..category.target = food;
    store.storage.box<Transaction>().put(source);
    group = AutoTransactionGroup(
      name: 'Harian',
      frequency: AutoScheduleFrequency.daily.index,
      scheduleHour: 0,
      startDate: DateTime(2020),
      nextExecutedAt: _day(0),
      nextScheduledFor: _slot(0),
    );
    store.storage.box<AutoTransactionGroup>().put(group);
    item =
        (await repo
                .createItem(
                  CreateAutoItemParams(
                    groupUlid: group.ulid,
                    template: templateOf(source),
                    sortOrder: 0,
                  ),
                )
                .run())
            .getOrElse((f) => throw Exception(f.message))
            .data!;
  });
  tearDown(() => store.close());

  test('ID, item asal, dan jadwal mengikuti api-sync.md', () async {
    await run();

    final tx = booked().single;
    expect(tx.ulid, recurringTransactionId(item.ulid, _slot(0)));
    expect(tx.recurringItemUlid, item.ulid);
    expect(tx.scheduledFor, _slot(0));
    expect(tx.occurredOn, _slot(0).substring(0, 10));
    expect(tx.amountMinor, 25);
    expect(reload().nextScheduledFor, _slot(1));
  });

  test('jadwal yang dijalankan dua kali hanya satu transaksi', () async {
    await run();
    pointAt(0);
    await run();

    expect(booked(), hasLength(1));
    expect(logs(), hasLength(1));
  });

  test('juga kalau transaksinya sudah dihapus pengguna', () async {
    await run();
    await transactions.deleteTransaction(ulid: booked().single.ulid).run();
    // * Tanpa catatan log, hanya ID yang tersisa sebagai penanda
    store.storage.box<AutoTransactionLog>().removeAll();
    pointAt(0);
    await run();

    expect(booked(), hasLength(1));
    expect(booked().single.deletedAt, isNotNull);
    expect(logs(), isEmpty);
  });

  test('jam perangkat dimundurkan tidak menggandakan transaksi', () async {
    pointAt(-1);
    await run();
    expect(booked(), hasLength(2));

    store.storage.box<AutoTransactionLog>().removeAll();
    pointAt(-1);
    await run();

    expect(booked(), hasLength(2));
  });

  for (final hours in [-13, -7, 7, 13]) {
    test(
      'zona waktu bergeser $hours jam: tanggal dan jam jadwal tetap',
      () async {
        // * Saat absolut yang sama kini terbaca sebagai jam lokal lain
        pointAt(0, instant: _day(0).add(Duration(hours: hours)));

        await run();

        expect(booked().single.scheduledFor, _slot(0));
        expect(reload().nextScheduledFor, _slot(1));
        expect(reload().nextExecutedAt, _day(1));
      },
    );

    // * Tanpa menjalankan scheduler: kapan grupnya jatuh tempo bergantung jam
    test('bergeser $hours jam pada data lama tanpa teks jadwal', () {
      pointAt(
        0,
        instant: _day(0).add(Duration(hours: hours ~/ 2)),
        withText: false,
      );

      expect(AutoScheduleCalculator.pointer(reload()), _day(0));
    });
  }
  test('jadwal berikutnya ikut digeser setelah zona waktu berubah', () async {
    pointAt(3, instant: _day(3).add(const Duration(hours: 9)));

    await run();

    expect(reload().nextExecutedAt, _day(3));
    expect(booked(), isEmpty);
  });

  test('data lama: jadwal terdekat menurut frekuensi', () {
    AutoTransactionGroup weekly(int frequency) => AutoTransactionGroup(
      name: 'G',
      frequency: frequency,
      scheduleHour: 8,
      dayOfWeek: DateTime.monday,
      dayOfMonth: 1,
      startDate: DateTime(2026),
    );
    // * Senin 08:00 yang kini terbaca Minggu 19:00
    expect(
      AutoScheduleCalculator.slotNear(
        weekly(AutoScheduleFrequency.weekly.index),
        DateTime(2026, 3, 1, 19),
      ),
      DateTime(2026, 3, 2, 8),
    );
    expect(
      AutoScheduleCalculator.slotNear(
        weekly(AutoScheduleFrequency.monthly.index),
        DateTime(2026, 2, 28, 19),
      ),
      DateTime(2026, 3, 1, 8),
    );
  });

  test('jam yang tidak ada karena DST tetap tertulis seperti di grup', () {
    final group = AutoTransactionGroup(
      name: 'G',
      scheduleHour: 2,
      scheduleMinute: 30,
      startDate: DateTime(2026),
    );

    expect(
      AutoScheduleCalculator.scheduledFor(group, DateTime(2026, 3, 29, 3, 30)),
      '2026-03-29T02:30',
    );
  });

  test('"Catat" untuk jadwal terlewat memakai ID tetap, sekali saja', () async {
    store.storage.box<AutoTransactionGroup>().put(
      reload()..missedPending = true,
    );
    pointAt(-10);
    final scheduler = AutoTransactionScheduler(
      repo: repo,
      transactionRepo: transactions,
      notifService: _FakeNotif(),
    );

    expect(await scheduler.resolveMissed(group.ulid, record: true), isTrue);

    expect(booked(), hasLength(11));
    expect(
      {for (final t in booked()) t.ulid},
      {
        for (var offset = -10; offset <= 0; offset++)
          recurringTransactionId(item.ulid, _slot(offset)),
      },
    );

    store.storage.box<AutoTransactionGroup>().put(
      reload()..missedPending = true,
    );
    store.storage.box<AutoTransactionLog>().removeAll();
    pointAt(-10);
    expect(await scheduler.resolveMissed(group.ulid, record: true), isTrue);

    expect(booked(), hasLength(11));
  });

  test('jadwal yang sudah tercatat berhasil di log tidak diulang', () async {
    // * Versi lama bisa mati setelah membukukan, sebelum memajukan jadwal;
    // * transaksinya tidak punya ID tetap
    store.storage.box<AutoTransactionLog>().put(
      AutoTransactionLog(
        scheduledAt: _day(0),
        executedAt: _day(0),
        status: AutoTransactionLogStatus.success.index,
        successCount: 1,
      )..group.target = group,
    );

    await run();

    expect(booked(), isEmpty);
    expect(reload().nextScheduledFor, _slot(1));
  });

  test('jadwal selama jeda dilewati, sesudahnya dibukukan', () async {
    store.storage.box<AutoTransactionGroup>().put(
      reload()
        ..isPaused = true
        ..pauseStartAt = _day(-4)
        ..pauseEndAt = _day(-1).add(const Duration(minutes: 1)),
    );
    pointAt(-3);

    await run();

    expect([for (final t in booked()) t.scheduledFor], [_slot(0)]);
    expect(
      [for (final l in logs()) l.logStatus],
      [
        AutoTransactionLogStatus.skipped,
        AutoTransactionLogStatus.skipped,
        AutoTransactionLogStatus.skipped,
        AutoTransactionLogStatus.success,
      ],
    );
  });

  test('mengubah atau menghapus transaksi asal tidak mengubah item', () async {
    await transactions
        .updateTransaction(
          UpdateTransactionParams(
            ulid: source.ulid,
            amount: 99,
            description: 'Lain',
          ),
        )
        .run();
    expect(reloadItem().amountMinor, 25);
    await transactions.deleteTransaction(ulid: source.ulid).run();

    await run();

    expect(reloadItem().description, 'Makan siang');
    expect(reloadItem().isComplete, isTrue);
    expect(booked().single.amountMinor, 25);
    expect(booked().single.description, 'Makan siang');
  });

  test('item yang masih menunjuk transaksi dilepas saat dijalankan', () async {
    AutoTransactionItem legacy(Transaction from) {
      final row = AutoTransactionItem(sortOrder: 1)
        ..group.target = group
        ..transaction.target = from;
      store.storage.box<AutoTransactionItem>().put(row);
      return row;
    }

    final gone = Transaction(amountMinor: 5, deletedAt: DateTime.now())
      ..asset.target = asset;
    store.storage.box<Transaction>().put(gone);
    final live = legacy(source);
    final dead = legacy(gone);

    await run();

    final box = store.storage.box<AutoTransactionItem>();
    expect(box.get(live.id)!.amountMinor, 25);
    expect(box.get(live.id)!.transaction.targetId, 0);
    expect(box.get(dead.id)!.isActive, isFalse);
    expect(box.get(dead.id)!.transaction.targetId, 0);
  });

  test('aset dan kategori yang dipakai item tidak bisa dihapus', () async {
    await transactions.deleteTransaction(ulid: source.ulid).run();
    final assets = AssetRepositoryImpl(store.storage, FakeAppFileStorage());
    final categories = CategoryRepositoryImpl(
      store.storage,
      FakeAppFileStorage(),
    );

    expect((await assets.deleteAsset(ulid: asset.ulid).run()).isLeft(), isTrue);
    expect(
      (await categories.deleteCategory(ulid: food.ulid).run()).isLeft(),
      isTrue,
    );
    expect(
      (await categories
              .updateCategory(
                UpdateCategoryParams(
                  ulid: food.ulid,
                  name: food.name,
                  type: CategoryType.income,
                ),
              )
              .run())
          .isLeft(),
      isTrue,
    );
  });

  test('isi item diperiksa seperti input transaksi', () async {
    Future<bool> rejected(AutoItemTemplate template) async =>
        (await repo
                .createItem(
                  CreateAutoItemParams(
                    groupUlid: group.ulid,
                    template: template,
                    sortOrder: 1,
                  ),
                )
                .run())
            .isLeft();
    AutoItemTemplate make({
      int amount = 10,
      CategoryType type = CategoryType.expense,
      String? description,
    }) => AutoItemTemplate(
      assetUlid: asset.ulid,
      categoryUlid: food.ulid,
      type: type,
      amountMinor: amount,
      description: description,
    );

    expect(await rejected(make(amount: 0)), isTrue);
    expect(await rejected(make(type: CategoryType.income)), isTrue);
    expect(await rejected(make(description: 'x' * 501)), isTrue);
    expect(await rejected(make()), isFalse);
  });

  test('menyimpan grup tanpa mengubah jadwal tidak menggesernya', () async {
    pointAt(-1);

    await repo
        .updateGroup(
          UpdateAutoGroupParams(
            ulid: group.ulid,
            name: 'Nama baru',
            scheduleHour: 0,
            scheduleMinute: 0,
            startDate: DateTime(2020),
          ),
        )
        .run();

    expect(reload().nextScheduledFor, _slot(-1));
  });

  test('grup tanpa jadwal berikutnya pulih saat disimpan', () async {
    store.storage.box<AutoTransactionGroup>().put(
      reload()
        ..nextExecutedAt = null
        ..nextScheduledFor = null,
    );

    await repo
        .updateGroup(UpdateAutoGroupParams(ulid: group.ulid, name: 'G'))
        .run();

    expect(reload().nextExecutedAt, isNotNull);
  });
}
