import 'package:ikuyo_finance/core/constants/server_limits.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/core/id/entity_id.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_fields.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

final _color = RegExp(r'^#[0-9A-Fa-f]{6}$');

/// Mencari data yang akan ditolak server. Hanya membaca: semua akses berada
/// dalam satu transaksi baca ObjectBox.
InspectionReport inspectData(Store store) =>
    store.runInTransaction(TxMode.read, () => _Inspection(store).run());

class _Inspection {
  final Store _store;
  final _issues = <DataIssue>[];

  _Inspection(this._store);

  List<T> _live<T>(DateTime? Function(T) deletedAt) => [
    for (final row in _store.box<T>().getAll())
      if (deletedAt(row) == null) row,
  ];

  void _add(
    DataIssueKind kind,
    DataEntity entity,
    String ulid,
    String label,
    Object source, [
    Object? value,
  ]) => _issues.add(
    DataIssue(
      kind: kind,
      entity: entity,
      ulid: ulid,
      label: label,
      source: source,
      value: value?.toString(),
    ),
  );

  InspectionReport run() {
    final assets = _live<Asset>((e) => e.deletedAt);
    final categories = _live<Category>((e) => e.deletedAt);
    final transactions = _live<Transaction>((e) => e.deletedAt);
    final budgets = _live<Budget>((e) => e.deletedAt);
    final groups = _live<AutoTransactionGroup>((e) => e.deletedAt);
    final items = _live<AutoTransactionItem>((e) => e.deletedAt);

    for (final a in assets) {
      _name(DataEntity.asset, a.ulid, a.name, a);
      // * Server membatasi saldo awal, bukan saldo terhitung
      _amount(DataEntity.asset, a.ulid, a.name, a, a.openingBalanceMinor);
    }
    categories.forEach(_category);
    transactions.forEach(_transaction);
    budgets.forEach(_budget);
    groups.forEach(_group);
    items.forEach(_item);
    _ids(DataEntity.asset, {for (final e in assets) e.ulid: (e.name, e)});
    _ids(DataEntity.category, {
      for (final e in categories) e.ulid: (e.name, e),
    });
    _ids(DataEntity.transaction, {
      for (final e in transactions) e.ulid: (e.description ?? '', e),
    });
    _ids(DataEntity.budget, {
      for (final e in budgets) e.ulid: (e.category.target?.name ?? '', e),
    });
    _ids(DataEntity.autoGroup, {for (final e in groups) e.ulid: (e.name, e)});
    _ids(DataEntity.autoItem, {
      for (final e in items) e.ulid: (e.group.target?.name ?? '', e),
    });

    return InspectionReport(
      issues: _issues,
      lowercaseTransactionIds: transactions
          .where((t) => t.ulid != toEntityId(t.ulid))
          .length,

      transactionsWithoutCategory: transactions
          .where((t) => t.category.target == null)
          .length,
      transactionsWithoutDate: transactions
          .where((t) => t.transactionDate == null)
          .length,
      localFileIcons: assets
          .where((a) => a.icon?.contains(RegExp(r'[/\\]')) ?? false)
          .length,
    );
  }

  void _category(Category c) {
    _name(DataEntity.category, c.ulid, c.name, c);
    void add(DataIssueKind kind, [Object? value]) =>
        _add(kind, DataEntity.category, c.ulid, c.name, c, value);

    final color = c.color;
    if (color != null && !_color.hasMatch(color)) {
      add(DataIssueKind.colorInvalid, color);
    }

    final parent = c.parent.target;
    if (parent == null) {
      if (c.parent.targetId != 0) add(DataIssueKind.missingParent);
      return;
    }
    if (parent.parent.target != null) add(DataIssueKind.categoryTooDeep);
    if (parent.type != c.type) add(DataIssueKind.kindDiffersFromParent);
  }

  void _transaction(Transaction t) {
    final label = t.description ?? '';
    void add(DataIssueKind kind, [Object? value]) =>
        _add(kind, DataEntity.transaction, t.ulid, label, t, value);

    _amount(
      DataEntity.transaction,
      t.ulid,
      label,
      t,
      t.amountMinor,
      mustBePositive: true,
    );
    if (t.asset.target == null) add(DataIssueKind.missingAsset);

    final category = t.category.target;
    if (category == null) {
      if (t.category.targetId != 0) add(DataIssueKind.missingCategory);
      if (!t.isExpense && t.incomeConfirmed != true) {
        add(DataIssueKind.uncategorizedIncome, t.amountMinor);
      }
    } else if (t.type != null && t.type != category.type) {
      add(DataIssueKind.kindMismatch, category.name);
    }

    if (label.runes.length > maxDescriptionLength) {
      add(DataIssueKind.descriptionTooLong, label.runes.length);
    }
  }

  void _item(AutoTransactionItem i) {
    final label = i.group.target?.name ?? '';
    void add(DataIssueKind kind, [Object? value]) =>
        _add(kind, DataEntity.autoItem, i.ulid, label, i, value);

    if (!i.isComplete) return add(DataIssueKind.templateMissing);
    _amount(
      DataEntity.autoItem,
      i.ulid,
      label,
      i,
      i.amountMinor,
      mustBePositive: true,
    );
    final category = i.category.target;
    if (category?.deletedAt != null) add(DataIssueKind.missingCategory);
    if (category != null && category.type != i.type) {
      add(DataIssueKind.kindMismatch, category.name);
    }
    final length = i.description?.runes.length ?? 0;
    if (length > maxDescriptionLength) {
      add(DataIssueKind.descriptionTooLong, length);
    }
  }

  void _budget(Budget b) {
    final category = b.category.target;
    final label = category?.name ?? '';
    void add(DataIssueKind kind) =>
        _add(kind, DataEntity.budget, b.ulid, label, b);

    _amount(
      DataEntity.budget,
      b.ulid,
      label,
      b,
      b.amountLimitMinor,
      mustBePositive: true,
    );
    if (category == null) {
      add(DataIssueKind.missingCategory);
    } else if (category.categoryType == CategoryType.income) {
      add(DataIssueKind.budgetOnIncomeCategory);
    }

    final start = b.startDate, end = b.endDate;
    if (b.period == BudgetPeriod.custom.index &&
        (start == null || end == null)) {
      add(DataIssueKind.customWithoutDates);
    }
    if (start != null && end != null && _isEarlierDay(end, start)) {
      add(DataIssueKind.endBeforeStart);
    }
  }

  void _group(AutoTransactionGroup g) {
    _name(DataEntity.autoGroup, g.ulid, g.name, g);
    void add(DataIssueKind kind, [Object? value]) =>
        _add(kind, DataEntity.autoGroup, g.ulid, g.name, g, value);

    final description = g.description;
    if (description != null &&
        description.runes.length > maxDescriptionLength) {
      add(DataIssueKind.descriptionTooLong, description.runes.length);
    }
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
      add(DataIssueKind.scheduleInvalid);
    }
    if (g.intervalDays > 365) {
      add(DataIssueKind.intervalTooLong, g.intervalDays);
    }
    final end = g.endDate;
    if (end != null && _isEarlierDay(end, g.startDate)) {
      add(DataIssueKind.endBeforeStart);
    }
  }

  bool _isEarlierDay(DateTime a, DateTime b) => DateTime(
    a.year,
    a.month,
    a.day,
  ).isBefore(DateTime(b.year, b.month, b.day));

  void _name(DataEntity entity, String ulid, String name, Object source) {
    if (name.isEmpty) {
      _add(DataIssueKind.nameEmpty, entity, ulid, name, source);
    } else if (name.runes.length > maxNameLength) {
      _add(DataIssueKind.nameTooLong, entity, ulid, name, source);
    }
  }

  void _amount(
    DataEntity entity,
    String ulid,
    String label,
    Object source,
    int? minor, {
    bool mustBePositive = false,
  }) {
    void add(DataIssueKind kind) =>
        _add(kind, entity, ulid, label, source, minor);

    if (minor == null) {
      add(DataIssueKind.amountNotConvertible);
      return;
    }
    if (mustBePositive && minor <= 0) add(DataIssueKind.amountNotPositive);
    if (!isWithinServerLimit(minor)) add(DataIssueKind.amountOverLimit);
  }

  void _ids(DataEntity entity, Map<String, (String, Object)> rows) {
    for (final MapEntry(:key, :value) in rows.entries) {
      if (!isEntityId(toEntityId(key))) {
        _add(DataIssueKind.idInvalid, entity, key, value.$1, value.$2, key);
      }
    }
    for (final originals in entityIdCollisions(rows.keys).values) {
      for (final ulid in originals) {
        final (label, source) = rows[ulid]!;
        _add(DataIssueKind.idCollision, entity, ulid, label, source, ulid);
      }
    }
  }
}
