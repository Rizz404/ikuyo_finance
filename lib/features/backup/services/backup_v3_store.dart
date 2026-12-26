/// Baca dan tulis [BackupV3] dari/ke database format baru.
library;

import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/service/currency_migration_service.dart';
import 'package:ikuyo_finance/core/storage/data_version.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/item_templates.dart';
import 'package:ikuyo_finance/features/backup/models/backup_v3.dart';
import 'package:ikuyo_finance/features/backup/services/backup_v3_validator.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_migration.dart';
import 'package:ikuyo_finance/features/data_migration/services/missed_schedules.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

String? _time(DateTime? value) => value?.toIso8601String();

DateTime? _date(Object? value) =>
    value == null ? null : DateTime.parse(value as String);

// * NaN dan tak hingga (hanya mungkin di baris terhapus) tidak bisa di-JSON
double? _legacy(double value) => value.isFinite ? value : null;

BackupV3 exportBackupV3(Store store) => store.runInTransaction(TxMode.read, () {
  // ! Data format lama belum punya nominal integer yang sah
  if (readDataVersion(store) < currentDataVersion) {
    throw StateError('data belum dimigrasi');
  }
  final currency = CurrencyMigrationService(
    ObjectBoxStorage.wrap(store),
  ).readMarker();
  // ! Tidak ditebak: database yang sudah dimigrasi selalu punya penanda
  if (currency == null) throw StateError('mata uang data belum ditetapkan');
  final legacy = store.box<DataVersion>().getAll().first.legacyCurrency;

  return BackupV3(
    createdAt: DateTime.now(),
    currency: currency,
    legacyCurrency: legacy == null ? null : CurrencyCode.values.byName(legacy),
    data: {
      'categories': [
        for (final c in store.box<Category>().getAll())
          {
            'ulid': c.ulid,
            'parentUlid': c.parent.target?.ulid,
            'name': c.name,
            'type': c.type,
            'icon': c.icon,
            'color': c.color,
            'createdAt': _time(c.createdAt),
            'updatedAt': _time(c.updatedAt),
            'deletedAt': _time(c.deletedAt),
          },
      ],
      'assets': [
        for (final a in store.box<Asset>().getAll())
          {
            'ulid': a.ulid,
            'name': a.name,
            'type': a.type,
            'legacyBalance': _legacy(a.balance),
            'openingBalanceMinor': a.openingBalanceMinor,
            'currency': a.currency,
            'icon': a.icon,
            'createdAt': _time(a.createdAt),
            'updatedAt': _time(a.updatedAt),
            'deletedAt': _time(a.deletedAt),
          },
      ],
      'transactions': [
        for (final t in store.box<Transaction>().getAll())
          {
            'ulid': t.ulid,
            'assetUlid': t.asset.target?.ulid,
            'categoryUlid': t.category.target?.ulid,
            'type': t.type,
            'legacyAmount': _legacy(t.amount),
            'amountMinor': t.amountMinor,
            'transactionDate': _time(t.transactionDate),
            'occurredOn': t.occurredOn,
            'isAdjustment': t.isAdjustment,
            'recurringItemUlid': t.recurringItemUlid,
            'scheduledFor': t.scheduledFor,
            'incomeConfirmed': t.incomeConfirmed,
            'description': t.description,
            'imagePath': t.imagePath,
            'createdAt': _time(t.createdAt),
            'updatedAt': _time(t.updatedAt),
            'deletedAt': _time(t.deletedAt),
          },
      ],
      'budgets': [
        for (final b in store.box<Budget>().getAll())
          {
            'ulid': b.ulid,
            'categoryUlid': b.category.target?.ulid,
            'legacyAmountLimit': _legacy(b.amountLimit),
            'amountLimitMinor': b.amountLimitMinor,
            'currency': b.currency,
            'period': b.period,
            'startDate': _time(b.startDate),
            'endDate': _time(b.endDate),
            'createdAt': _time(b.createdAt),
            'updatedAt': _time(b.updatedAt),
            'deletedAt': _time(b.deletedAt),
          },
      ],
      'autoGroups': [
        for (final g in store.box<AutoTransactionGroup>().getAll())
          {
            'ulid': g.ulid,
            'name': g.name,
            'description': g.description,
            'isActive': g.isActive,
            'isPaused': g.isPaused,
            'pauseStartAt': _time(g.pauseStartAt),
            'pauseEndAt': _time(g.pauseEndAt),
            'frequency': g.frequency,
            'scheduleHour': g.scheduleHour,
            'scheduleMinute': g.scheduleMinute,
            'dayOfWeek': g.dayOfWeek,
            'dayOfMonth': g.dayOfMonth,
            'monthOfYear': g.monthOfYear,
            'intervalDays': g.intervalDays,
            'activeDaysMask': g.activeDaysMask,
            'startDate': _time(g.startDate),
            'endDate': _time(g.endDate),
            'nextExecutedAt': _time(g.nextExecutedAt),
            'lastExecutedAt': _time(g.lastExecutedAt),
            'effectiveFrom': g.effectiveFrom,
            'nextScheduledFor': g.nextScheduledFor,
            'missedPending': g.missedPending,
            'createdAt': _time(g.createdAt),
            'updatedAt': _time(g.updatedAt),
            'deletedAt': _time(g.deletedAt),
          },
      ],
      'autoItems': [
        for (final i in store.box<AutoTransactionItem>().getAll())
          {
            'ulid': i.ulid,
            'groupUlid': i.group.target?.ulid,
            'transactionUlid': i.transaction.target?.ulid,
            'assetUlid': i.asset.target?.ulid,
            'categoryUlid': i.category.target?.ulid,
            'type': i.type,
            'amountMinor': i.amountMinor,
            'description': i.description,
            'isActive': i.isActive,
            'sortOrder': i.sortOrder,
            'createdAt': _time(i.createdAt),
            'updatedAt': _time(i.updatedAt),
            'deletedAt': _time(i.deletedAt),
          },
      ],
      'autoLogs': [
        for (final l in store.box<AutoTransactionLog>().getAll())
          {
            'ulid': l.ulid,
            'groupUlid': l.group.target?.ulid,
            'scheduledAt': _time(l.scheduledAt),
            'executedAt': _time(l.executedAt),
            'status': l.status,
            'successCount': l.successCount,
            'failureCount': l.failureCount,
            'errorMessage': l.errorMessage,
            'createdAt': _time(l.createdAt),
            'updatedAt': _time(l.updatedAt),
          },
      ],
    },
  );
});

/// Mengganti seluruh isi dengan [backup] dalam satu transaksi: file yang rusak
/// (ID ganda, relasi tidak dikenal, nilai salah) tidak mengubah apa pun
void importBackupV3(Store store, BackupV3 backup) {
  validateBackupV3(backup);
  store.runInTransaction(TxMode.write, () {
    store.box<AutoTransactionLog>().removeAll();
    store.box<AutoTransactionItem>().removeAll();
    store.box<AutoTransactionGroup>().removeAll();
    store.box<Transaction>().removeAll();
    store.box<Budget>().removeAll();
    store.box<Category>().removeAll();
    store.box<Asset>().removeAll();
    store.box<DataVersion>().removeAll();

    // * Putaran pertama menulis baris; relasi diisi setelah semua id ada
    Map<String, T> write<T>(
      String table,
      T Function(Map<String, dynamic> row) build,
    ) {
      final result = <String, T>{};
      for (final row in backup.data[table]!) {
        final ulid = row['ulid'] as String;
        if (result.containsKey(ulid)) {
          throw FormatException('ID ganda di $table: $ulid');
        }
        final object = build(row);
        store.box<T>().put(object);
        result[ulid] = object;
      }
      return result;
    }

    T? ref<T>(Map<String, T> known, Object? ulid) {
      if (ulid == null) return null;
      final target = known[ulid];
      if (target == null) throw FormatException('relasi tidak dikenal: $ulid');
      return target;
    }

    // * Kosong berarti nilai yang tidak bisa di-JSON (NaN atau tak hingga),
    // * dan validator hanya mengizinkannya di baris terhapus
    double legacy(Map<String, dynamic> row, String key) =>
        (row[key] as num?)?.toDouble() ?? double.nan;

    final categories = write<Category>(
      'categories',
      (r) => Category(
        ulid: r['ulid'] as String,
        name: r['name'] as String,
        type: r['type'] as int,
        icon: r['icon'] as String?,
        color: r['color'] as String?,
        createdAt: _date(r['createdAt']),
        updatedAt: _date(r['updatedAt']),
        deletedAt: _date(r['deletedAt']),
      ),
    );
    for (final row in backup.data['categories']!) {
      final category = categories[row['ulid']]!;
      category.parent.target = ref(categories, row['parentUlid']);
      store.box<Category>().put(category);
    }

    final assets = write<Asset>(
      'assets',
      (r) => Asset(
        ulid: r['ulid'] as String,
        name: r['name'] as String,
        type: r['type'] as int,
        balance: legacy(r, 'legacyBalance'),
        openingBalanceMinor: r['openingBalanceMinor'] as int?,
        currency: r['currency'] as String?,
        icon: r['icon'] as String?,
        createdAt: _date(r['createdAt']),
        updatedAt: _date(r['updatedAt']),
        deletedAt: _date(r['deletedAt']),
      ),
    );

    final transactions = write<Transaction>('transactions', (r) {
      final transaction = Transaction(
        ulid: r['ulid'] as String,
        amount: legacy(r, 'legacyAmount'),
        type: r['type'] as int,
        amountMinor: r['amountMinor'] as int?,
        transactionDate: _date(r['transactionDate']),
        occurredOn: r['occurredOn'] as String?,
        isAdjustment: r['isAdjustment'] as bool?,
        recurringItemUlid: r['recurringItemUlid'] as String?,
        scheduledFor: r['scheduledFor'] as String?,
        incomeConfirmed: r['incomeConfirmed'] as bool?,
        description: r['description'] as String?,
        imagePath: r['imagePath'] as String?,
        createdAt: _date(r['createdAt']),
        updatedAt: _date(r['updatedAt']),
        deletedAt: _date(r['deletedAt']),
      );
      transaction.asset.target = ref(assets, r['assetUlid']);
      transaction.category.target = ref(categories, r['categoryUlid']);
      return transaction;
    });

    write<Budget>('budgets', (r) {
      final budget = Budget(
        ulid: r['ulid'] as String,
        amountLimit: legacy(r, 'legacyAmountLimit'),
        amountLimitMinor: r['amountLimitMinor'] as int?,
        currency: r['currency'] as String?,
        period: r['period'] as int,
        startDate: _date(r['startDate']),
        endDate: _date(r['endDate']),
        createdAt: _date(r['createdAt']),
        updatedAt: _date(r['updatedAt']),
        deletedAt: _date(r['deletedAt']),
      );
      budget.category.target = ref(categories, r['categoryUlid']);
      return budget;
    });

    final groups = write<AutoTransactionGroup>(
      'autoGroups',
      (r) => AutoTransactionGroup(
        ulid: r['ulid'] as String,
        name: r['name'] as String,
        description: r['description'] as String?,
        isActive: r['isActive'] as bool,
        isPaused: r['isPaused'] as bool,
        pauseStartAt: _date(r['pauseStartAt']),
        pauseEndAt: _date(r['pauseEndAt']),
        frequency: r['frequency'] as int,
        scheduleHour: r['scheduleHour'] as int,
        scheduleMinute: r['scheduleMinute'] as int,
        dayOfWeek: r['dayOfWeek'] as int?,
        dayOfMonth: r['dayOfMonth'] as int?,
        monthOfYear: r['monthOfYear'] as int?,
        intervalDays: r['intervalDays'] as int,
        activeDaysMask: r['activeDaysMask'] as int,
        startDate: _date(r['startDate'])!,
        endDate: _date(r['endDate']),
        nextExecutedAt: _date(r['nextExecutedAt']),
        lastExecutedAt: _date(r['lastExecutedAt']),
        effectiveFrom: r['effectiveFrom'] as String?,
        nextScheduledFor: r['nextScheduledFor'] as String?,
        missedPending: r['missedPending'] as bool?,
        createdAt: _date(r['createdAt']),
        updatedAt: _date(r['updatedAt']),
        deletedAt: _date(r['deletedAt']),
      ),
    );

    write<AutoTransactionItem>('autoItems', (r) {
      final item = AutoTransactionItem(
        ulid: r['ulid'] as String,
        type: r['type'] as int?,
        amountMinor: r['amountMinor'] as int?,
        description: r['description'] as String?,
        isActive: r['isActive'] as bool,
        sortOrder: r['sortOrder'] as int,
        createdAt: _date(r['createdAt']),
        updatedAt: _date(r['updatedAt']),
        deletedAt: _date(r['deletedAt']),
      );
      item.group.target = ref(groups, r['groupUlid']);
      item.transaction.target = ref(transactions, r['transactionUlid']);
      item.asset.target = ref(assets, r['assetUlid']);
      item.category.target = ref(categories, r['categoryUlid']);
      return item;
    });

    write<AutoTransactionLog>('autoLogs', (r) {
      final log = AutoTransactionLog(
        ulid: r['ulid'] as String,
        scheduledAt: _date(r['scheduledAt'])!,
        executedAt: _date(r['executedAt'])!,
        status: r['status'] as int,
        successCount: r['successCount'] as int,
        failureCount: r['failureCount'] as int,
        errorMessage: r['errorMessage'] as String?,
        createdAt: _date(r['createdAt']),
        updatedAt: _date(r['updatedAt']),
      );
      log.group.target = ref(groups, r['groupUlid']);
      return log;
    });

    // * File dari sebelum item punya isi sendiri masih menunjuk transaksi
    detachItemTemplates(store);
    markMissedSchedules(store, DateTime.now());
    CurrencyMigrationService(
      ObjectBoxStorage.wrap(store),
    ).markStoredCurrency(backup.currency);
    writeDataVersion(store, backup.legacyCurrency);
  });
}
