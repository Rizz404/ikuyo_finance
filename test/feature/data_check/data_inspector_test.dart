// Satu kasus per baris tabel "Data yang akan ditolak server" di
// docs/rencana-tahap-4.md, termasuk yang tidak ada di data uji.
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';
import 'package:ikuyo_finance/features/data_check/services/data_inspector.dart';
import 'package:ikuyo_finance/features/data_migration/services/legacy_converter.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

import '../../support/objectbox_test_store.dart';

void main() {
  late ObjectBoxTestStore store;
  late Asset asset;
  late Category expense;
  late Category income;

  Box<T> box<T>() => store.storage.box<T>();

  setUp(() async {
    store = await ObjectBoxTestStore.open();
    asset = Asset(name: 'Cash', type: 0, openingBalanceMinor: 0);
    expense = Category(name: 'Food', type: CategoryType.expense.index);
    income = Category(name: 'Salary', type: CategoryType.income.index);
    box<Asset>().put(asset);
    box<Category>().putMany([expense, income]);
  });
  tearDown(() => store.close());

  Transaction tx({
    int? amount = 1000,
    CategoryType type = CategoryType.expense,
    Category? category,
    String? ulid,
    String? description,
    bool withAsset = true,
  }) {
    final t = Transaction(
      amountMinor: amount,
      type: type.index,
      ulid: ulid,
      description: description,
      transactionDate: DateTime(2026),
    );
    if (withAsset) t.asset.target = asset;
    t.category.target = category;
    box<Transaction>().put(t);
    return t;
  }

  Set<DataIssueKind> kindsOf(String ulid) => inspectData(
    store.storage.store,
  ).issues.where((i) => i.ulid == ulid).map((i) => i.kind).toSet();
  Budget budget({
    int limit = 100,
    BudgetPeriod period = BudgetPeriod.monthly,
    Category? category,
    DateTime? start,
    DateTime? end,
  }) {
    final b = Budget(
      amountLimitMinor: limit,
      period: period.index,
      startDate: start,
      endDate: end,
    )..category.target = category;
    box<Budget>().put(b);
    return b;
  }

  AutoTransactionGroup group({
    String name = 'Monthly',
    String? description,
    int interval = 1,
    DateTime? end,
  }) {
    final g = AutoTransactionGroup(
      name: name,
      description: description,
      intervalDays: interval,
      startDate: DateTime(2026, 5, 10),
      endDate: end,
    );
    box<AutoTransactionGroup>().put(g);
    return g;
  }

  test('data wajar tidak ditandai', () {
    final t = tx(category: expense);
    final b = budget(category: expense);
    final g = group(end: DateTime(2026, 5, 10));

    expect(kindsOf(t.ulid), isEmpty);
    expect(kindsOf(b.ulid), isEmpty);
    expect(kindsOf(g.ulid), isEmpty);
    expect(kindsOf(asset.ulid), isEmpty);
  });

  test('jenis transaksi beda dengan kategori', () {
    final t = tx(category: income);
    expect(kindsOf(t.ulid), {DataIssueKind.kindMismatch});
  });

  test('nominal nol dan negatif', () {
    final zero = tx(amount: 0);
    final negative = tx(amount: -5);
    expect(kindsOf(zero.ulid), {DataIssueKind.amountNotPositive});
    expect(kindsOf(negative.ulid), {DataIssueKind.amountNotPositive});
  });

  // * Desimal berlebih hanya ada di data lama, jadi diperiksa sebelum konversi
  test('IDR berdesimal, tetapi bukan sisa hitungan double', () {
    final half = Transaction(amount: 1500.5);
    final noise = Transaction(amount: 505.41999999999996);
    box<Transaction>().putMany([half, noise]);
    List<String> rounded(CurrencyCode currency) => [
      for (final r in checkLegacyData(store.storage.store, currency).rounding)
        r.ulid,
    ];

    expect(rounded(CurrencyCode.idr), [half.ulid, noise.ulid]);
    expect(rounded(CurrencyCode.usd), isEmpty);
  });

  test('nominal yang tidak terkonversi dan yang melebihi batas', () {
    final missing = tx(amount: null);
    final huge = tx(amount: 2000000000000000);
    expect(kindsOf(missing.ulid), {DataIssueKind.amountNotConvertible});
    expect(kindsOf(huge.ulid), {DataIssueKind.amountOverLimit});
  });

  test('anggaran di kategori pemasukan, tanpa kategori, dan tanpa tanggal', () {
    final onIncome = budget(category: income);
    final orphan = budget();
    final custom = budget(period: BudgetPeriod.custom, category: expense);
    final reversed = budget(
      period: BudgetPeriod.custom,
      category: expense,
      start: DateTime(2026, 5, 2),
      end: DateTime(2026, 5, 1),
    );

    expect(kindsOf(onIncome.ulid), {DataIssueKind.budgetOnIncomeCategory});
    expect(kindsOf(orphan.ulid), {DataIssueKind.missingCategory});
    expect(kindsOf(custom.ulid), {DataIssueKind.customWithoutDates});
    expect(kindsOf(reversed.ulid), {DataIssueKind.endBeforeStart});
  });

  test('kategori terlalu dalam, beda jenis, nama dan warna', () {
    final child = Category(name: 'Coffee', type: CategoryType.expense.index)
      ..parent.target = expense;
    box<Category>().put(child);
    final grandchild = Category(name: 'Beans', type: CategoryType.income.index)
      ..parent.target = child;
    final odd = Category(
      name: 'x' * 101,
      type: CategoryType.expense.index,
      color: 'red',
    );
    box<Category>().putMany([grandchild, odd]);

    expect(kindsOf(child.ulid), isEmpty);
    expect(kindsOf(grandchild.ulid), {
      DataIssueKind.categoryTooDeep,
      DataIssueKind.kindDiffersFromParent,
    });
    expect(kindsOf(odd.ulid), {
      DataIssueKind.nameTooLong,
      DataIssueKind.colorInvalid,
    });
  });

  // * ObjectBox mengosongkan relasi saat targetnya dihapus, jadi relasi yang
  // * menggantung hanya mungkin kalau ditulis setelah targetnya hilang
  test('relasi yang menunjuk data yang sudah tidak ada', () {
    final gone = Category(name: 'Gone', type: CategoryType.expense.index);
    box<Category>().put(gone);
    box<Category>().remove(gone.id);
    final child = Category(name: 'Child', type: CategoryType.expense.index)
      ..parent.targetId = gone.id;
    box<Category>().put(child);
    final t = tx()..category.targetId = gone.id;
    box<Transaction>().put(t);
    final noAsset = tx(withAsset: false);

    expect(kindsOf(child.ulid), {DataIssueKind.missingParent});
    expect(kindsOf(t.ulid), {DataIssueKind.missingCategory});
    expect(kindsOf(noAsset.ulid), {DataIssueKind.missingAsset});
  });

  test('pemasukan tanpa kategori ditanyakan, pengeluaran tidak', () {
    final asIncome = tx(type: CategoryType.income);
    final asExpense = tx();

    expect(kindsOf(asIncome.ulid), {DataIssueKind.uncategorizedIncome});
    expect(kindsOf(asExpense.ulid), isEmpty);
  });

  test('item otomatis tanpa template', () {
    final item = AutoTransactionItem()..group.target = group();
    box<AutoTransactionItem>().put(item);

    expect(kindsOf(item.ulid), {DataIssueKind.templateMissing});
  });

  test('panjang teks, interval, dan tanggal akhir grup', () {
    final long = group(name: 'n' * 101, description: 'd' * 501);
    final empty = group(name: '');
    final odd = group(interval: 366, end: DateTime(2026, 5, 9));
    final t = tx(description: 'd' * 501);

    expect(kindsOf(long.ulid), {
      DataIssueKind.nameTooLong,
      DataIssueKind.descriptionTooLong,
    });
    expect(kindsOf(empty.ulid), {DataIssueKind.nameEmpty});
    expect(kindsOf(odd.ulid), {
      DataIssueKind.intervalTooLong,
      DataIssueKind.endBeforeStart,
    });
    expect(kindsOf(t.ulid), {DataIssueKind.descriptionTooLong});
  });

  test('panjang dihitung per karakter, bukan per unit UTF-16', () {
    final t = tx(description: '😀' * 500);
    expect(kindsOf(t.ulid), isEmpty);
  });

  test('ID tidak sah dan ID yang bentrok setelah huruf besar', () {
    final bad = tx(ulid: 'bukan-ulid');
    final lower = tx(ulid: '01arz3ndektsv4rrffq69g5fav');
    final upper = tx(ulid: '01ARZ3NDEKTSV4RRFFQ69G5FAV');

    expect(kindsOf(bad.ulid), {DataIssueKind.idInvalid});
    expect(kindsOf(lower.ulid), {DataIssueKind.idCollision});
    expect(kindsOf(upper.ulid), {DataIssueKind.idCollision});
  });
}
