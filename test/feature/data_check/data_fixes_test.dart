// Tindakan untuk transaksi tanpa kategori dan tanpa aset.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';
import 'package:ikuyo_finance/features/data_check/services/data_fixes.dart';
import 'package:ikuyo_finance/features/data_check/services/data_inspector.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/money.dart';
import '../../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApp app;
  late Asset wallet;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
    app = await TestApp.boot();
    wallet = Asset(
      name: 'Wallet',
      type: AssetType.cash.index,
      openingBalanceMinor: 1000,
      currency: 'idr',
    );
    app.storage.box<Asset>().put(wallet);
  });
  tearDown(() => app.close());

  Transaction tx(
    int minor, {
    CategoryType type = CategoryType.income,
    bool withAsset = true,
    String description = 'Uang',
  }) {
    final t = Transaction(
      amountMinor: minor,
      type: type.index,
      description: description,
      transactionDate: DateTime(2026, 3, 4),
      occurredOn: '2026-03-04',
      isAdjustment: false,
    );
    if (withAsset) t.asset.target = wallet;
    app.storage.box<Transaction>().put(t);
    return t;
  }

  Transaction stored(Transaction t) =>
      app.storage.box<Transaction>().get(t.id)!;

  int balance() => balanceOf(app.storage, wallet);

  DataFixes fixes() => DataFixes(app.storage.store);

  Iterable<DataIssueKind> issuesOf(Transaction t) => inspectData(
    app.storage.store,
  ).issues.where((i) => i.ulid == t.ulid).map((i) => i.kind);

  test('pemasukan yang dipastikan tidak ditanyakan lagi', () {
    final t = tx(300);
    expect(issuesOf(t), [DataIssueKind.uncategorizedIncome]);

    fixes().confirmIncome(t.ulid);

    expect(issuesOf(t), isEmpty);
    expect(balance(), 1300);
  });

  test('jadi pengeluaran: saldo tetap atau berkurang dua kali', () {
    final keep = tx(300);
    final reduce = tx(100);
    expect(balance(), 1400);

    fixes().convertToExpense(keep.ulid, keepBalance: true);
    expect(balance(), 1400);
    fixes().convertToExpense(reduce.ulid, keepBalance: false);
    expect(balance(), 1200);

    expect(stored(keep).direction, CategoryType.expense);
    expect(stored(reduce).direction, CategoryType.expense);
    // * Dipanggil lagi tidak menggeser saldo awal
    fixes().convertToExpense(keep.ulid, keepBalance: true);
    expect(balance(), 1200);
  });

  test('pindah ke aset tidak mengubah saldo, hapus memberi penanda', () {
    tx(200);
    final inOrphan = tx(500, withAsset: false);
    final outOrphan = tx(70, type: CategoryType.expense, withAsset: false);
    final gone = tx(10, withAsset: false);

    fixes().moveToAsset([inOrphan.ulid, outOrphan.ulid], wallet.ulid);
    fixes().deleteOrphans([gone.ulid]);

    expect(balance(), 1200);
    expect(stored(inOrphan).asset.targetId, wallet.id);
    expect(stored(outOrphan).asset.targetId, wallet.id);
    expect(stored(gone).deletedAt, isNotNull);
    expect(issuesOf(inOrphan), [DataIssueKind.uncategorizedIncome]);
    expect(issuesOf(gone), isEmpty);
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(app.build());
    await tester.pumpAndSettle();
    app.router.push('/data-check');
    await tester.pumpAndSettle();
  }

  testWidgets('dua hasil saldo ditampilkan sebelum mengubah', (tester) async {
    final t = tx(300, description: 'Kopi');
    await open(tester);

    await tester.tap(find.text('Transaction: Kopi'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fix_is_expense')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Wallet stays Rp 1.300'), findsOneWidget);
    expect(find.textContaining('Wallet becomes Rp 700'), findsOneWidget);
    expect(stored(t).direction, CategoryType.income);

    await tester.tap(find.byKey(const Key('fix_keep_balance')));
    await tester.pumpAndSettle();

    expect(stored(t).direction, CategoryType.expense);
    expect(balance(), 1300);
    expect(find.text('Transaction: Kopi'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('"Nanti" tidak mengubah apa pun', (tester) async {
    final t = tx(300, description: 'Kopi');
    await open(tester);

    await tester.tap(find.text('Transaction: Kopi'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fix_later')));
    await tester.pumpAndSettle();

    expect(stored(t).incomeConfirmed, isNull);
    expect(find.text('Transaction: Kopi'), findsOneWidget);
  });

  testWidgets('transaksi tanpa aset dipindahkan sekaligus', (tester) async {
    final a = tx(
      50,
      type: CategoryType.expense,
      withAsset: false,
      description: 'Parkir',
    );
    final b = tx(
      60,
      type: CategoryType.expense,
      withAsset: false,
      description: 'Bensin',
    );
    await open(tester);

    await tester.tap(find.text('Transaction: Parkir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('orphan_select_all')));
    await tester.tap(find.byKey(const Key('orphan_asset')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wallet').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('orphan_move')));
    await tester.pumpAndSettle();

    expect(stored(a).asset.targetId, wallet.id);
    expect(stored(b).asset.targetId, wallet.id);
    expect(balance(), 1000);
    expect(find.text('Every transaction has an asset'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
