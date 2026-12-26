// Isi database per kolom, untuk membandingkan sebelum dan sesudah migrasi.
import 'package:ikuyo_finance/core/currency/models/currency_marker.dart';
import 'package:ikuyo_finance/core/storage/data_version.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

typedef Row = Map<String, Object?>;
typedef Dump = Map<String, Map<int, Row>>;

int? _t(DateTime? value) => value?.millisecondsSinceEpoch;

// * NaN tidak sama dengan dirinya sendiri
Object _n(double value) => value.isNaN ? 'NaN' : value;

Dump dumpStore(Store store) => {
  'assets': {
    for (final a in store.box<Asset>().getAll())
      a.id: {
        'ulid': a.ulid,
        'name': a.name,
        'type': a.type,
        'balance': _n(a.balance),
        'icon': a.icon,
        'openingBalanceMinor': a.openingBalanceMinor,
        'currency': a.currency,
        'createdAt': _t(a.createdAt),
        'updatedAt': _t(a.updatedAt),
        'deletedAt': _t(a.deletedAt),
      },
  },
  'categories': {
    for (final c in store.box<Category>().getAll())
      c.id: {
        'ulid': c.ulid,
        'parentId': c.parent.targetId,
        'name': c.name,
        'type': c.type,
        'icon': c.icon,
        'color': c.color,
        'createdAt': _t(c.createdAt),
        'updatedAt': _t(c.updatedAt),
        'deletedAt': _t(c.deletedAt),
      },
  },
  'transactions': {
    for (final t in store.box<Transaction>().getAll())
      t.id: {
        'ulid': t.ulid,
        'assetId': t.asset.targetId,
        'categoryId': t.category.targetId,
        'amount': _n(t.amount),
        'type': t.type,
        'transactionDate': _t(t.transactionDate),
        'description': t.description,
        'imagePath': t.imagePath,
        'amountMinor': t.amountMinor,
        'occurredOn': t.occurredOn,
        'isAdjustment': t.isAdjustment,
        'recurringItemUlid': t.recurringItemUlid,
        'scheduledFor': t.scheduledFor,
        'incomeConfirmed': t.incomeConfirmed,
        'createdAt': _t(t.createdAt),
        'updatedAt': _t(t.updatedAt),
        'deletedAt': _t(t.deletedAt),
      },
  },
  'budgets': {
    for (final b in store.box<Budget>().getAll())
      b.id: {
        'ulid': b.ulid,
        'categoryId': b.category.targetId,
        'amountLimit': _n(b.amountLimit),
        'period': b.period,
        'startDate': _t(b.startDate),
        'endDate': _t(b.endDate),
        'amountLimitMinor': b.amountLimitMinor,
        'currency': b.currency,
        'createdAt': _t(b.createdAt),
        'updatedAt': _t(b.updatedAt),
        'deletedAt': _t(b.deletedAt),
      },
  },
  'autoGroups': {
    for (final g in store.box<AutoTransactionGroup>().getAll())
      g.id: {
        'ulid': g.ulid,
        'name': g.name,
        'description': g.description,
        'isActive': g.isActive,
        'isPaused': g.isPaused,
        'pauseStartAt': _t(g.pauseStartAt),
        'pauseEndAt': _t(g.pauseEndAt),
        'frequency': g.frequency,
        'scheduleHour': g.scheduleHour,
        'scheduleMinute': g.scheduleMinute,
        'dayOfWeek': g.dayOfWeek,
        'dayOfMonth': g.dayOfMonth,
        'monthOfYear': g.monthOfYear,
        'intervalDays': g.intervalDays,
        'activeDaysMask': g.activeDaysMask,
        'startDate': _t(g.startDate),
        'endDate': _t(g.endDate),
        'nextExecutedAt': _t(g.nextExecutedAt),
        'lastExecutedAt': _t(g.lastExecutedAt),
        'effectiveFrom': g.effectiveFrom,
        'nextScheduledFor': g.nextScheduledFor,
        'missedPending': g.missedPending,
        'createdAt': _t(g.createdAt),
        'updatedAt': _t(g.updatedAt),
        'deletedAt': _t(g.deletedAt),
      },
  },
  'autoItems': {
    for (final i in store.box<AutoTransactionItem>().getAll())
      i.id: {
        'ulid': i.ulid,
        'groupId': i.group.targetId,
        'transactionId': i.transaction.targetId,
        'assetId': i.asset.targetId,
        'categoryId': i.category.targetId,
        'type': i.type,
        'amountMinor': i.amountMinor,
        'description': i.description,
        'isActive': i.isActive,
        'sortOrder': i.sortOrder,
        'createdAt': _t(i.createdAt),
        'updatedAt': _t(i.updatedAt),
        'deletedAt': _t(i.deletedAt),
      },
  },
  'autoLogs': {
    for (final l in store.box<AutoTransactionLog>().getAll())
      l.id: {
        'ulid': l.ulid,
        'groupId': l.group.targetId,
        'scheduledAt': _t(l.scheduledAt),
        'executedAt': _t(l.executedAt),
        'status': l.status,
        'successCount': l.successCount,
        'failureCount': l.failureCount,
        'errorMessage': l.errorMessage,
        'createdAt': _t(l.createdAt),
        'updatedAt': _t(l.updatedAt),
      },
  },
  // * Tanpa updatedAt: waktunya memang berbeda di tiap percobaan
  'marker': {
    for (final m in store.box<CurrencyMarker>().getAll())
      m.id: {'currency': m.currency},
  },
  'version': {
    for (final v in store.box<DataVersion>().getAll())
      v.id: {'version': v.version, 'legacyCurrency': v.legacyCurrency},
  },
};
