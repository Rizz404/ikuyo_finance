import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApp app;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      StorageKeys.currency: 'idr',
      'cached_exchange_rates': '{"usd":1.0,"idr":16800.0,"eur":0.85}',
      'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    rootBundle.clear();
    app = await TestApp.boot();
  });
  tearDown(() => app.close());

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(app.build());
    await tester.pumpAndSettle();
    app.router.push('/data-check');
    await tester.pumpAndSettle();
  }

  testWidgets('tanpa masalah menampilkan keadaan kosong', (tester) async {
    await open(tester);

    expect(find.text('Nothing needs fixing'), findsOneWidget);
  });

  testWidgets('mengetuk baris membuka layar ubah data itu', (tester) async {
    final asset = Asset(name: 'Wallet', type: AssetType.cash.index);
    final salary = Category(name: 'Salary', type: CategoryType.income.index);
    app.storage.box<Asset>().put(asset);
    app.storage.box<Category>().put(salary);
    app.storage.box<Budget>().put(
      Budget(amountLimitMinor: 100)..category.target = salary,
    );
    app.storage.box<Transaction>().put(
      Transaction(amountMinor: 0, type: 1, description: 'Kosong')
        ..asset.target = asset,
    );

    await open(tester);

    expect(find.text('Transaction: Kosong'), findsOneWidget);
    expect(find.text('Budget: Salary'), findsOneWidget);
    await tester.tap(find.text('Transaction: Kosong'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Transaction'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('aset bisa dibuka, disalin, dan ditambah tanpa error', (
    tester,
  ) async {
    app.storage.box<Asset>().put(
      Asset(
        name: 'n' * 101,
        type: AssetType.cash.index,
        openingBalanceMinor: 0,
      ),
    );

    await open(tester);
    await tester.tap(find.textContaining('Asset: '));
    await tester.pumpAndSettle();
    expect(find.text('Edit Asset'), findsOneWidget);

    final copy = find.text('Copy Asset');
    await tester.ensureVisible(copy);
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('anggaran, grup, dan item dibuka tanpa error', (tester) async {
    final salary = Category(name: 'Salary', type: CategoryType.income.index);
    app.storage.box<Category>().put(salary);
    app.storage.box<Budget>().put(
      Budget(amountLimitMinor: 100)..category.target = salary,
    );
    final group = AutoTransactionGroup(name: '', startDate: DateTime.now());
    app.storage.box<AutoTransactionGroup>().put(group);
    app.storage.box<AutoTransactionItem>().put(
      AutoTransactionItem()..group.target = group,
    );

    await open(tester);
    for (final (row, title) in [
      ('Budget: ', 'Edit Budget'),
      ('Auto group: ', 'Edit Auto Group'),
      ('Auto item: ', 'Edit Item'),
    ]) {
      await tester.tap(find.textContaining(row));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget, reason: title);
      expect(tester.takeException(), isNull, reason: title);
      app.router.pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('kategori dibuka lalu daftar diperiksa ulang', (tester) async {
    final food = Category(name: 'n' * 101, type: CategoryType.expense.index);
    app.storage.box<Category>().put(food);

    await open(tester);
    await tester.tap(find.textContaining('Category: '));
    await tester.pumpAndSettle();
    expect(find.text('Edit Category'), findsOneWidget);

    food.name = 'Food';
    app.storage.box<Category>().put(food);
    app.router.pop();
    await tester.pumpAndSettle();

    expect(find.text('Nothing needs fixing'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
