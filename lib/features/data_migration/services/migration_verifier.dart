/// Pencocokan sebelum commit. ! Sengaja tidak memakai kode konversi: nilai
/// baru dibaca ulang dari database lalu dibandingkan dengan salinan nilai lama
/// yang dibaca sebelum konversi, supaya satu kesalahan tidak lolos dua kali.
library;

import 'dart:math';

import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/models/currency_marker.dart';
import 'package:ikuyo_finance/core/storage/data_version.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_calculator.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

typedef _Asset = ({String ulid, double balance, bool live});
typedef _Category = ({String ulid, int type, int parent});
typedef _Transaction = ({
  String ulid,
  double amount,
  int? type,
  int asset,
  int category,
  DateTime? date,
  DateTime created,
  String? description,
  bool live,
});
typedef _Budget = ({String ulid, double limit, int category, bool live});
typedef _Item = ({String ulid, int group, int transaction, bool active});

// * Frekuensi: 0 harian, 1 setiap N hari, 2 mingguan, 3 bulanan, 4 tahunan
bool _scheduleInRange(AutoTransactionGroup g) {
  if (g.frequency < 0 || g.frequency > 4) return false;
  final used = <(int?, int, int)>[
    (g.scheduleHour, 0, 23),
    (g.scheduleMinute, 0, 59),
    if (g.frequency == 0) (g.activeDaysMask, 0, 127),
    if (g.frequency == 1) (g.intervalDays, 1, _noLimit),
    if (g.frequency == 2) (g.dayOfWeek, 1, 7),
    if (g.frequency >= 3) (g.dayOfMonth, 1, 31),
    if (g.frequency == 4) (g.monthOfYear, 1, 12),
  ];
  return used.every((e) => e.$1 == null || e.$1! >= e.$2 && e.$1! <= e.$3);
}

const _noLimit = 1 << 62;

/// Nilai format lama, dibaca sebelum konversi
class LegacySnapshot {
  final Map<int, _Asset> _assets;
  final Map<int, _Category> _categories;
  final Map<int, _Transaction> _transactions;
  final Map<int, _Budget> _budgets;
  final Map<int, ({String ulid, String from, String? next, bool active})>
  _groups;
  final Map<int, _Item> _items;
  final Map<int, ({String ulid, int group})> _logs;

  LegacySnapshot.read(Store store)
    : _assets = {
        for (final e in store.box<Asset>().getAll())
          e.id: (ulid: e.ulid, balance: e.balance, live: e.deletedAt == null),
      },
      _categories = {
        for (final e in store.box<Category>().getAll())
          e.id: (ulid: e.ulid, type: e.type, parent: e.parent.targetId),
      },
      _transactions = {
        for (final e in store.box<Transaction>().getAll())
          e.id: (
            ulid: e.ulid,
            amount: e.amount,
            type: e.type,
            asset: e.asset.targetId,
            category: e.category.targetId,
            date: e.transactionDate,
            created: e.createdAt,
            description: e.description,
            live: e.deletedAt == null,
          ),
      },
      _budgets = {
        for (final e in store.box<Budget>().getAll())
          e.id: (
            ulid: e.ulid,
            limit: e.amountLimit,
            category: e.category.targetId,
            live: e.deletedAt == null,
          ),
      },
      _groups = {
        for (final e in store.box<AutoTransactionGroup>().getAll())
          e.id: (
            ulid: e.ulid,
            from: AutoScheduleCalculator.legacyEffectiveFrom(e),
            next: AutoScheduleCalculator.legacyScheduledFor(e),
            active: e.isActive && _scheduleInRange(e),
          ),
      },
      _items = {
        for (final e in store.box<AutoTransactionItem>().getAll())
          e.id: (
            ulid: e.ulid,
            group: e.group.targetId,
            transaction: e.transaction.targetId,
            active: e.isActive,
          ),
      },
      _logs = {
        for (final e in store.box<AutoTransactionLog>().getAll())
          e.id: (ulid: e.ulid, group: e.group.targetId),
      };

  /// Membaca ulang database; melempar [MigrationException] kalau berbeda
  void verify(Store store, CurrencyCode currency) {
    final scale = pow(10, Currency.currencies[currency]!.decimalDigits);

    void check(bool ok, String what) {
      if (!ok) {
        throw MigrationException(
          MigrationFailure.verificationFailed,
          detail: what,
        );
      }
    }

    // * Sisa hitungan double: beberapa ulp, tidak pernah mendekati satu satuan
    double slack(double scaled) => max(1e-6, scaled.abs() * 4.5e-16);

    // * Nilai baru paling jauh setengah satuan terkecil dari nilai lama
    bool near(int? minor, double value) {
      final scaled = value * scale;
      return minor != null && (minor - scaled).abs() <= 0.5 + slack(scaled);
    }

    // * Jumlah baris sama, ID huruf besar, dan tidak ada yang bentrok
    void identity(String name, Map<int, String> old, Map<int, String> now) {
      check(old.length == now.length, 'jumlah $name');
      for (final MapEntry(:key, :value) in old.entries) {
        check(now[key] == value.toUpperCase(), 'ID $name $value');
      }
      check(now.values.toSet().length == now.length, 'ID ganda $name');
    }

    final transactions = {
      for (final t in store.box<Transaction>().getAll()) t.id: t,
    };
    identity(
      'transaksi',
      {for (final e in _transactions.entries) e.key: e.value.ulid},
      {for (final t in transactions.values) t.id: t.ulid},
    );
    final effect = <int, int>{};
    final totals = <(int, int), (int, double, double)>{};
    for (final MapEntry(key: id, value: old) in _transactions.entries) {
      final now = transactions[id]!;
      final direction = old.type == 0 || old.type == 1
          ? old.type!
          : _categories[old.category]?.type ?? CategoryType.income.index;
      final date = old.date ?? old.created;
      check(
        now.amount.compareTo(old.amount) == 0,
        'nominal lama transaksi ${now.ulid}',
      );
      check(
        near(now.amountMinor, old.amount) ||
            !old.live && now.amountMinor == null,
        'nominal transaksi ${now.ulid}',
      );
      check(now.type == direction, 'arah transaksi ${now.ulid}');
      check(
        now.asset.targetId == old.asset &&
            now.category.targetId == old.category,
        'relasi transaksi ${now.ulid}',
      );
      check(
        now.transactionDate == date &&
            now.occurredOn == date.toIso8601String().substring(0, 10),
        'tanggal transaksi ${now.ulid}',
      );
      check(
        now.isAdjustment == false &&
            now.recurringItemUlid == null &&
            now.scheduledFor == null,
        'kolom baru transaksi ${now.ulid}',
      );
      check(
        (now.deletedAt == null) == old.live,
        'status hapus transaksi ${now.ulid}',
      );
      if (!old.live) continue;
      final minor = now.amountMinor!;
      effect[old.asset] =
          (effect[old.asset] ?? 0) +
          (now.type == CategoryType.expense.index ? -minor : minor);
      final (sum, value, tolerance) =
          totals[(old.asset, direction)] ?? (0, 0.0, 0.0);
      // * Hanya baris berdesimal yang boleh bergeser, sebesar pecahannya;
      // * total data bulat harus persis sama
      final scaled = old.amount * scale;
      totals[(old.asset, direction)] = (
        sum + minor,
        value + old.amount,
        tolerance + (scaled - scaled.roundToDouble()).abs() + slack(scaled),
      );
    }
    for (final (sum, value, tolerance) in totals.values) {
      check(
        (sum - value * scale).abs() <= tolerance,
        'total nominal per aset dan arah',
      );
    }

    final assets = {for (final a in store.box<Asset>().getAll()) a.id: a};
    identity(
      'aset',
      {for (final e in _assets.entries) e.key: e.value.ulid},
      {for (final a in assets.values) a.id: a.ulid},
    );
    for (final MapEntry(key: id, value: old) in _assets.entries) {
      final now = assets[id]!;
      check(
        now.balance.compareTo(old.balance) == 0,
        'saldo lama aset ${now.ulid}',
      );
      check(now.currency == currency.name, 'mata uang aset ${now.ulid}');
      check(
        (now.deletedAt == null) == old.live,
        'status hapus aset ${now.ulid}',
      );
      if (!old.live) continue;
      final opening = now.openingBalanceMinor;
      check(
        opening != null && near(opening + (effect[id] ?? 0), old.balance),
        'saldo aset ${now.ulid}',
      );
    }

    final categories = {
      for (final c in store.box<Category>().getAll()) c.id: c,
    };
    identity(
      'kategori',
      {for (final e in _categories.entries) e.key: e.value.ulid},
      {for (final c in categories.values) c.id: c.ulid},
    );
    for (final MapEntry(key: id, value: old) in _categories.entries) {
      final now = categories[id]!;
      check(
        now.parent.targetId == old.parent && now.type == old.type,
        'relasi kategori ${now.ulid}',
      );
    }

    final budgets = {for (final b in store.box<Budget>().getAll()) b.id: b};
    identity(
      'anggaran',
      {for (final e in _budgets.entries) e.key: e.value.ulid},
      {for (final b in budgets.values) b.id: b.ulid},
    );
    for (final MapEntry(key: id, value: old) in _budgets.entries) {
      final now = budgets[id]!;
      check(
        now.amountLimit.compareTo(old.limit) == 0 &&
            (near(now.amountLimitMinor, old.limit) ||
                !old.live && now.amountLimitMinor == null),
        'nominal anggaran ${now.ulid}',
      );
      check(now.currency == currency.name, 'mata uang anggaran ${now.ulid}');
      check(
        (now.deletedAt == null) == old.live,
        'status hapus anggaran ${now.ulid}',
      );
      check(
        now.category.targetId == old.category,
        'relasi anggaran ${now.ulid}',
      );
    }

    final groups = {
      for (final g in store.box<AutoTransactionGroup>().getAll()) g.id: g,
    };
    identity(
      'grup otomatis',
      {for (final e in _groups.entries) e.key: e.value.ulid},
      {for (final g in groups.values) g.id: g.ulid},
    );
    for (final MapEntry(key: id, value: old) in _groups.entries) {
      check(
        groups[id]!.effectiveFrom == old.from,
        'effectiveFrom grup ${old.ulid}',
      );
      check(
        groups[id]!.nextScheduledFor == old.next,
        'jadwal grup ${old.ulid}',
      );
      check(groups[id]!.isActive == old.active, 'status grup ${old.ulid}');
    }

    final items = {
      for (final i in store.box<AutoTransactionItem>().getAll()) i.id: i,
    };
    identity(
      'item otomatis',
      {for (final e in _items.entries) e.key: e.value.ulid},
      {for (final i in items.values) i.id: i.ulid},
    );
    for (final MapEntry(key: id, value: old) in _items.entries) {
      final now = items[id]!;
      check(
        now.group.targetId == old.group && now.transaction.targetId == 0,
        'relasi item ${now.ulid}',
      );
      final template = _transactions[old.transaction]?.live == true
          ? transactions[old.transaction]
          : null;
      check(
        template == null
            ? !now.isActive &&
                  now.amountMinor == null &&
                  now.type == null &&
                  now.description == null &&
                  now.asset.targetId == 0 &&
                  now.category.targetId == 0
            : now.isActive == old.active &&
                  now.amountMinor == template.amountMinor &&
                  now.type == template.type &&
                  now.description ==
                      _transactions[old.transaction]!.description &&
                  now.asset.targetId == _transactions[old.transaction]!.asset &&
                  now.category.targetId ==
                      _transactions[old.transaction]!.category,
        'template item ${now.ulid}',
      );
    }

    final logs = {
      for (final l in store.box<AutoTransactionLog>().getAll()) l.id: l,
    };
    identity(
      'log otomatis',
      {for (final e in _logs.entries) e.key: e.value.ulid},
      {for (final l in logs.values) l.id: l.ulid},
    );
    for (final MapEntry(key: id, value: old) in _logs.entries) {
      check(logs[id]!.group.targetId == old.group, 'relasi log ${old.ulid}');
    }

    final marker = store.box<CurrencyMarker>().getAll();
    check(
      marker.length == 1 && marker.single.currency == currency.name,
      'penanda mata uang',
    );
    final version = store.box<DataVersion>().getAll();
    check(
      version.length == 1 &&
          version.single.version == currentDataVersion &&
          version.single.legacyCurrency == currency.name,
      'versi data',
    );
  }
}
