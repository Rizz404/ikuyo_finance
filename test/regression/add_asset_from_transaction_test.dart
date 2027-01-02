// Tombol tambah aset di formulir transaksi: halaman aset terbuka, setelah
// disimpan kembali ke formulir, dan isian sebelumnya tetap ada.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/shared/widgets/app_button.dart';
import 'package:ikuyo_finance/shared/widgets/app_searchable_dropdown.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApp app;
  late Asset wallet;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      StorageKeys.currency: 'idr',
      'cached_exchange_rates': '{"usd":1.0,"idr":16800.0,"eur":0.85}',
      'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    rootBundle.clear();
    app = await TestApp.boot();
    wallet = Asset(
      name: 'Wallet',
      type: AssetType.cash.index,
      openingBalanceMinor: 1000,
    );
    app.storage.box<Asset>().put(wallet);
  });
  tearDown(() => app.close());

  Finder field(String name) => find.byWidgetPredicate(
    (w) => w is FormBuilderTextField && w.name == name,
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  Future<void> tapButton(WidgetTester tester, String label) async {
    final button = find.widgetWithText(AppButton, label);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await settle(tester);
  }

  Future<void> addAsset(WidgetTester tester) async {
    await tester.enterText(field('name'), 'Tabungan');
    await tapButton(tester, 'Add Asset');
  }

  Future<void> addAssetFromForm(WidgetTester tester) async {
    await tester.enterText(field('amount'), '2500');
    await tester.enterText(field('description'), 'Kopi');
    final add = find.byTooltip('Add Asset');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await addAsset(tester);
  }

  Future<void> pickNewAsset(WidgetTester tester) async {
    final dropdown = find.byWidgetPredicate(
      (w) => w is AppSearchableDropdown && w.name == 'assetUlid',
    );
    await tester.ensureVisible(dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tabungan'));
    await tester.pumpAndSettle();
  }

  testWidgets('dari Tambah Transaksi: kembali ke formulir dengan isian utuh', (
    tester,
  ) async {
    app.storage.box<Category>().put(
      Category(name: 'Gaji', type: CategoryType.income.index),
    );
    await tester.pumpWidget(app.build());
    await tester.pumpAndSettle();
    app.router.pushNamed('transaction-add');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();

    await addAssetFromForm(tester);

    expect(find.text('Add Transaction'), findsWidgets);
    expect(find.text('2.500'), findsOneWidget);
    expect(find.text('Kopi'), findsOneWidget);
    await pickNewAsset(tester);
    await tapButton(tester, 'Add Transaction');

    expect(tester.takeException(), isNull);
    final stored = app.storage.box<Transaction>().getAll().single;
    expect(stored.amountMinor, 2500);
    expect(stored.description, 'Kopi');
    expect(stored.direction, CategoryType.income);
    expect(stored.asset.target!.name, 'Tabungan');
  });

  testWidgets('dari Ubah Transaksi: kembali ke formulir dengan isian utuh', (
    tester,
  ) async {
    final t = Transaction(
      amountMinor: 100,
      type: CategoryType.expense.index,
      transactionDate: DateTime.now(),
    )..asset.target = wallet;
    app.storage.box<Transaction>().put(t);
    await tester.pumpWidget(app.build());
    await tester.pumpAndSettle();
    app.router.push('/transaction/edit', extra: t);
    await tester.pumpAndSettle();

    await addAssetFromForm(tester);

    expect(find.text('Edit Transaction'), findsOneWidget);
    expect(find.text('2.500'), findsOneWidget);
    expect(find.text('Kopi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dari tab Aset: tambah aset tetap berfungsi', (tester) async {
    await tester.pumpWidget(app.build());
    await tester.pumpAndSettle();
    app.router.go('/asset');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await addAsset(tester);

    expect(tester.takeException(), isNull);
    expect(app.storage.box<Asset>().count(), 2);
    expect(find.text('Tabungan'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });
}
