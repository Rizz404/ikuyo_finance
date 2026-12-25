/// Aturan konversi data format lama, dipakai migrasi dan impor backup 1.x/2.x.
/// Sumber nominal selalu kolom `double`; semua kolom baru ditimpa.
library;

import 'dart:math';

import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/service/currency_migration_service.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/core/id/entity_id.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_fields.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

/// Pilihan awal di konfirmasi mata uang (tabel "Mata uang data lama" di
/// docs/rencana-tahap-4.md): (pilihan awal, perlu peringatan)
(CurrencyCode?, bool) suggestCurrency(
  CurrencyCode? stored, {
  required bool fractional,
}) {
  if (stored != null && stored != CurrencyCode.idr) return (stored, false);
  return fractional ? (null, true) : (CurrencyCode.idr, false);
}

MigrationPreview previewLegacyData(Store store, String? preferredCurrency) =>
    store.runInTransaction(TxMode.read, () {
      final marker = CurrencyMigrationService(
        ObjectBoxStorage.wrap(store),
      ).readMarker();
      final preference = CurrencyCode.values
          .where((c) => c.name == preferredCurrency)
          .firstOrNull;
      final balances = [
        for (final a in store.box<Asset>().getAll())
          if (a.deletedAt == null) (a.name, a.balance),
      ];
      final amounts = [
        for (final t in store.box<Transaction>().getAll())
          if (t.deletedAt == null) (t.description ?? '', t.amount),
      ];
      final limits = [
        for (final b in store.box<Budget>().getAll())
          if (b.deletedAt == null) b.amountLimit,
      ];
      bool fraction(double v) => v.isFinite && hasExcessDecimals(v, 0);
      final (preselected, warn) = suggestCurrency(
        marker ?? preference,
        fractional:
            balances.any((e) => fraction(e.$2)) ||
            amounts.any((e) => fraction(e.$2)) ||
            limits.any(fraction),
      );
      // * Contoh berdesimal didahulukan karena paling menunjukkan mata uangnya
      List<(String, double)> samples(List<(String, double)> rows) => [
        ...rows.where((e) => fraction(e.$2)),
        ...rows.where((e) => e.$2 != 0 && !fraction(e.$2)),
      ].take(3).toList();
      return MigrationPreview(
        preselected: preselected,
        warnFractional: warn,
        balanceSamples: samples(balances),
        amountSamples: samples(amounts),
      );
    });

/// Memeriksa tanpa mengubah: penghalang migrasi dan pembulatan yang perlu
/// disetujui
MigrationCheck checkLegacyData(Store store, CurrencyCode currency) =>
    store.runInTransaction(TxMode.read, () {
      final digits = Currency.currencies[currency]!.decimalDigits;
      final scale = pow(10, digits);
      final blockers = <DataIssue>[];
      final rounding = <RoundingItem>[];

      int? convert(
        DataEntity entity,
        String ulid,
        String label,
        Object source,
        double value,
      ) {
        final int minor;
        try {
          minor = amountToMinor(value, digits);
        } on ArgumentError {
          blockers.add(
            DataIssue(
              kind: DataIssueKind.amountNotConvertible,
              entity: entity,
              ulid: ulid,
              label: label,
              value: '$value',
              source: source,
            ),
          );
          return null;
        }
        if (hasExcessDecimals(value, digits)) {
          rounding.add(
            RoundingItem(
              entity: entity,
              ulid: ulid,
              label: label,
              value: value,
              minor: minor,
            ),
          );
        }
        return minor;
      }

      void collisions<T>(
        DataEntity entity,
        List<T> rows,
        String Function(T) ulidOf,
        String Function(T) labelOf,
      ) {
        final byId = {for (final row in rows) ulidOf(row): row};
        for (final group in entityIdCollisions(rows.map(ulidOf)).values) {
          for (final ulid in group) {
            final row = byId[ulid] as T;
            blockers.add(
              DataIssue(
                kind: DataIssueKind.idCollision,
                entity: entity,
                ulid: ulid,
                label: labelOf(row),
                value: ulid,
                source: row as Object,
              ),
            );
          }
        }
      }

      final assets = store.box<Asset>().getAll();
      final categories = store.box<Category>().getAll();
      final transactions = store.box<Transaction>().getAll();
      final budgets = store.box<Budget>().getAll();

      // * Per aset: pengaruh transaksi sebelum dan sesudah dibulatkan
      final before = <int, double>{};
      final after = <int, int>{};
      for (final t in transactions) {
        if (t.deletedAt != null) continue;
        final minor = convert(
          DataEntity.transaction,
          t.ulid,
          t.description ?? '',
          t,
          t.amount,
        );
        final sign = t.isExpense ? -1 : 1;
        final asset = t.asset.targetId;
        before[asset] = (before[asset] ?? 0) + sign * t.amount;
        after[asset] = (after[asset] ?? 0) + sign * (minor ?? 0);
      }
      final shift = <String, double>{};
      for (final a in assets) {
        if (a.deletedAt != null) continue;
        final minor = convert(DataEntity.asset, a.ulid, a.name, a, a.balance);
        if (minor == null) continue;
        final moved =
            minor -
            (after[a.id] ?? 0) -
            (a.balance - (before[a.id] ?? 0)) * scale;
        if (moved.abs() > 1e-6) shift[a.ulid] = moved;
      }
      for (final b in budgets) {
        if (b.deletedAt != null) continue;
        convert(
          DataEntity.budget,
          b.ulid,
          b.category.target?.name ?? '',
          b,
          b.amountLimit,
        );
      }

      collisions(DataEntity.asset, assets, (e) => e.ulid, (e) => e.name);
      collisions(DataEntity.category, categories, (e) => e.ulid, (e) => e.name);
      collisions(
        DataEntity.transaction,
        transactions,
        (e) => e.ulid,
        (e) => e.description ?? '',
      );
      collisions(
        DataEntity.budget,
        budgets,
        (e) => e.ulid,
        (e) => e.category.target?.name ?? '',
      );
      collisions(
        DataEntity.autoGroup,
        store.box<AutoTransactionGroup>().getAll(),
        (e) => e.ulid,
        (e) => e.name,
      );
      collisions(
        DataEntity.autoItem,
        store.box<AutoTransactionItem>().getAll(),
        (e) => e.ulid,
        (e) => e.group.target?.name ?? '',
      );

      collisions(
        DataEntity.autoLog,
        store.box<AutoTransactionLog>().getAll(),
        (e) => e.ulid,
        (e) => e.group.target?.name ?? '',
      );

      return MigrationCheck(
        blockers: blockers,
        rounding: rounding,
        openingShift: shift,
      );
    });

String _two(int value) => value.toString().padLeft(2, '0');

String _date(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// Mengisi kolom baru dari kolom lama. Panggil di dalam write transaction,
/// setelah [checkLegacyData] tidak menemukan penghalang. [onTable] dipanggil
/// setelah tiap jenis data ditulis.
void convertLegacyData(
  Store store,
  CurrencyCode currency, {
  void Function()? onTable,
}) {
  final digits = Currency.currencies[currency]!.decimalDigits;

  // * Baris terhapus tidak diperiksa sebelumnya; kalau nilainya tidak bisa
  // * dikonversi, kolom barunya dibiarkan kosong (kolom lama tetap ada)
  int? minor(double value, DateTime? deletedAt) {
    try {
      return amountToMinor(value, digits);
    } on ArgumentError {
      if (deletedAt == null) rethrow;
      return null;
    }
  }

  final transactions = store.box<Transaction>().getAll();
  final effect = <int, int>{};
  for (final t in transactions) {
    t.ulid = toEntityId(t.ulid);
    t.type = t.direction.index;
    t.transactionDate ??= t.createdAt;
    t.occurredOn = _date(t.transactionDate!);
    t.amountMinor = minor(t.amount, t.deletedAt);
    t.isAdjustment = false;
    t.recurringItemUlid = null;
    t.scheduledFor = null;
    if (t.deletedAt == null) {
      final asset = t.asset.targetId;
      effect[asset] =
          (effect[asset] ?? 0) +
          (t.isExpense ? -t.amountMinor! : t.amountMinor!);
    }
  }
  store.box<Transaction>().putMany(transactions);
  onTable?.call();

  final assets = store.box<Asset>().getAll();
  for (final a in assets) {
    a.ulid = toEntityId(a.ulid);
    a.currency = currency.name;
    final balance = minor(a.balance, a.deletedAt);
    a.openingBalanceMinor = balance == null
        ? null
        : balance - (effect[a.id] ?? 0);
  }
  store.box<Asset>().putMany(assets);
  onTable?.call();

  final categories = store.box<Category>().getAll();
  for (final c in categories) {
    c.ulid = toEntityId(c.ulid);
  }
  store.box<Category>().putMany(categories);
  onTable?.call();

  final budgets = store.box<Budget>().getAll();
  for (final b in budgets) {
    b.ulid = toEntityId(b.ulid);
    b.currency = currency.name;
    b.amountLimitMinor = minor(b.amountLimit, b.deletedAt);
  }
  store.box<Budget>().putMany(budgets);
  onTable?.call();

  final groups = store.box<AutoTransactionGroup>().getAll();
  for (final g in groups) {
    g.ulid = toEntityId(g.ulid);
    // * Semua jadwal sebelum jadwal berikutnya sudah ditangani versi lama
    final from = g.nextExecutedAt ?? g.createdAt;
    g.effectiveFrom = '${_date(from)}T${_two(from.hour)}:${_two(from.minute)}';
    if (hasInvalidSchedule(
      frequency: g.frequency,
      hour: g.scheduleHour,
      minute: g.scheduleMinute,
      dayOfWeek: g.dayOfWeek,
      dayOfMonth: g.dayOfMonth,
      monthOfYear: g.monthOfYear,
      intervalDays: g.intervalDays,
      activeDaysMask: g.activeDaysMask,
    )) {
      g.isActive = false;
    }
  }
  store.box<AutoTransactionGroup>().putMany(groups);
  onTable?.call();

  final items = store.box<AutoTransactionItem>().getAll();
  for (final i in items) {
    i.ulid = toEntityId(i.ulid);
    final template = i.template;
    i.asset.targetId = template?.asset.targetId ?? 0;
    i.category.targetId = template?.category.targetId ?? 0;
    i.type = template?.type;
    i.amountMinor = template?.amountMinor;
    i.description = template?.description;
    // * Tanpa template tidak bisa jalan; dilengkapi pengguna nanti
    if (template == null) i.isActive = false;
  }
  store.box<AutoTransactionItem>().putMany(items);
  onTable?.call();

  final logs = store.box<AutoTransactionLog>().getAll();
  for (final l in logs) {
    l.ulid = toEntityId(l.ulid);
  }
  store.box<AutoTransactionLog>().putMany(logs);
  onTable?.call();
}
