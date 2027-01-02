// Dropdown yang dibuat ulang setelah jenis diganti tidak boleh menyimpan
// pilihan lama yang tidak terlihat.
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/shared/widgets/app_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApp app;
  late Asset asset;
  late Category food;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      StorageKeys.currency: 'idr',
      'cached_exchange_rates': '{"usd":1.0,"idr":16800.0,"eur":0.85}',
      'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    rootBundle.clear();
    app = await TestApp.boot();
    asset = Asset(
      name: 'Wallet',
      type: AssetType.cash.index,
      openingBalanceMinor: 1000,
    );
    food = Category(name: 'Food', type: CategoryType.expense.index);
    app.storage.box<Asset>().put(asset);
    app.storage.box<Category>().put(food);
  });
  tearDown(() => app.close());

  Future<void> open(WidgetTester tester, String location) async {
    await tester.pumpWidget(app.build());
    await tester.pumpAndSettle();
    app.router.push(location);
    await tester.pumpAndSettle();
  }

  void select(WidgetTester tester, String name, Object value) => tester
      .state<FormBuilderState>(find.byType(FormBuilder).last)
      .fields[name]!
      .didChange(value);

  Future<void> submit(WidgetTester tester, String label) async {
    final button = find.widgetWithText(AppButton, label);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'mengganti jenis transaksi membuang kategori yang sudah dipilih',
    (tester) async {
      await open(tester, '/transaction/add');
      select(tester, 'assetUlid', asset.ulid);
      select(tester, 'categoryUlid', food.ulid);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Income'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(FormBuilderTextField).first, '500');

      await submit(tester, 'Add Transaction');

      final stored = app.storage.box<Transaction>().getAll().single;
      expect(stored.direction, CategoryType.income);
      expect(stored.category.target, isNull);
    },
  );

  testWidgets('mengganti jenis kategori membuang induk yang sudah dipilih', (
    tester,
  ) async {
    await open(tester, '/categories/add');
    select(tester, 'parentUlid', food.ulid);
    select(tester, 'type', CategoryType.income.index);
    await tester.pumpAndSettle();
    final name = find.byWidgetPredicate(
      (w) => w is FormBuilderTextField && w.name == 'name',
    );
    await tester.enterText(name, 'Salary');

    await submit(tester, 'Add Category');

    final stored = app.storage.box<Category>().getAll().firstWhere(
      (c) => c.name == 'Salary',
    );
    expect(stored.parent.target, isNull);
  });
}
