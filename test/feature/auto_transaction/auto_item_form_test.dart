// Formulir item otomatis: isian sendiri dan "salin dari transaksi".
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/service/currency_migration_service.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/core/utils/local_time.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/shared/widgets/app_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApp app;
  late Asset wallet;
  late Category food;
  late AutoTransactionGroup group;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      StorageKeys.currency: 'idr',
      'cached_exchange_rates': '{"usd":1.0,"idr":16800.0,"eur":0.85}',
      'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    rootBundle.clear();
    app = await TestApp.boot();
    wallet = Asset(name: 'Wallet', type: 0);
    app.storage.box<Asset>().put(wallet);
    food = Category(name: 'Food', type: CategoryType.expense.index);
    app.storage.box<Category>().put(food);
    app.storage.box<Transaction>().put(
      Transaction(
          amountMinor: 45000,
          type: CategoryType.expense.index,
          description: 'Lunch',
          transactionDate: DateTime.now(),
          occurredOn: localDay(DateTime.now()),
          isAdjustment: false,
        )
        ..asset.target = wallet
        ..category.target = food,
    );
    group = AutoTransactionGroup(name: 'Daily', startDate: DateTime.now());
    app.storage.box<AutoTransactionGroup>().put(group);
  });
  tearDown(() => app.close());

  Future<void> open(
    WidgetTester tester,
    String location, [
    Object? extra,
  ]) async {
    tester.view.physicalSize = const Size(1200, 3200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app.build());
    await tester.pumpAndSettle();
    app.router.push(location, extra: extra);
    await tester.pumpAndSettle();
  }

  Finder field(String name) => find.byWidgetPredicate(
    (w) => w is FormBuilderTextField && w.name == name,
  );

  Future<void> pick(WidgetTester tester, String label, String option) async {
    await tester.tap(find.text(label).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    final button = find.widgetWithText(AppButton, 'Save');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  List<AutoTransactionItem> items() =>
      app.storage.box<AutoTransactionItem>().getAll();

  testWidgets('salin dari transaksi mengisi formulir dan bisa diubah', (
    tester,
  ) async {
    await open(tester, '/auto-transaction/items/add', group);

    await pick(tester, 'Copy from a transaction', 'Lunch');
    await tester.enterText(field('itemDescription'), 'Makan kantor');
    await save(tester);

    final item = items().single;
    expect(item.amountMinor, 45000);
    expect(item.type, CategoryType.expense.index);
    expect(item.asset.targetId, wallet.id);
    expect(item.category.targetId, food.id);
    expect(item.description, 'Makan kantor');
    expect(item.transaction.targetId, 0);
  });

  testWidgets('diisi langsung; mengganti jenis mengosongkan kategori', (
    tester,
  ) async {
    await open(tester, '/auto-transaction/items/add', group);

    await pick(tester, 'Copy from a transaction', 'Lunch');
    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();
    await tester.enterText(field('itemAmount'), '5000');
    await save(tester);

    final item = items().single;
    expect(item.type, CategoryType.income.index);
    expect(item.category.targetId, 0);
    expect(item.amountMinor, 5000);
  });

  testWidgets('daftar item menampilkan nominal lengkap dengan desimal', (
    tester,
  ) async {
    CurrencyMigrationService(app.storage).markStoredCurrency(CurrencyCode.usd);
    app.storage.box<AutoTransactionItem>().put(
      AutoTransactionItem(type: 1, amountMinor: 12950, description: 'Internet')
        ..group.target = group
        ..asset.target = wallet,
    );

    await open(tester, '/auto-transaction/items', group);

    expect(find.textContaining('129.50'), findsOneWidget);
  });

  testWidgets('tanpa nominal dan aset tidak tersimpan', (tester) async {
    await open(tester, '/auto-transaction/items/add', group);

    await save(tester);

    expect(items(), isEmpty);
  });

  testWidgets('nominal di atas batas server ditolak, tanpa galat', (
    tester,
  ) async {
    await open(tester, '/auto-transaction/items/add', group);

    await pick(tester, 'Copy from a transaction', 'Lunch');
    await tester.enterText(field('itemAmount'), '9' * 20);
    await save(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('The amount is too large'), findsOneWidget);
    expect(items(), isEmpty);
  });

  testWidgets('satu item sekaligus saat membuat grup', (tester) async {
    await open(tester, '/auto-transaction/add');

    await tester.tap(find.text('Quick single item'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Copy from a transaction'));
    await pick(tester, 'Copy from a transaction', 'Lunch');
    tester
        .state<FormBuilderState>(find.byType(FormBuilder))
        .fields['startDate']!
        .didChange(DateTime.now());
    await save(tester);

    final item = items().single;
    expect(item.amountMinor, 45000);
    expect(item.group.target!.name, 'Lunch');
  });
}
