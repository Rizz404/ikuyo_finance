// Celah yang ditemukan uji mutasi bagian 8, lewat layar aslinya.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:ikuyo_finance/features/transaction/widgets/calendar_transaction_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/shared/widgets/app_button.dart';
import 'package:ikuyo_finance/shared/widgets/app_searchable_dropdown.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/mixed_currencies.dart';
import '../../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApp app;
  late MixedData data;

  Future<void> boot({
    CurrencyCode main = CurrencyCode.idr,
    bool online = true,
  }) async {
    SharedPreferences.setMockInitialValues({
      StorageKeys.currency: main.name,
      if (online) ...{
        'cached_exchange_rates': '{"usd":1.0,"idr":16000.0,"jpy":160.0}',
        'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
      },
    });
    rootBundle.clear();
    app = await TestApp.boot(rates: online ? testRates : null);
    data = MixedData(
      app.storage,
      main: main,
      day: DateTime(DateTime.now().year, DateTime.now().month),
    );
  }

  tearDown(() => app.close());

  Future<void> open(
    WidgetTester tester,
    String location, [
    Object? extra,
  ]) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app.build());
    await tester.pumpAndSettle();
    if (extra == null) {
      app.router.go(location);
    } else {
      app.router.go(location, extra: extra);
    }
    await tester.pumpAndSettle();
  }

  Finder field(String name) => find.byWidgetPredicate(
    (w) => w is FormBuilderTextField && w.name == name,
  );

  String? value(WidgetTester tester, String name) =>
      tester
              .state<FormBuilderState>(find.byType(FormBuilder))
              .fields[name]
              ?.value
          as String?;

  Future<void> pick(WidgetTester tester, String label, String option) async {
    await tester.tap(find.text(label).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester, String button) async {
    final finder = find.widgetWithText(AppButton, button);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  testWidgets('item otomatis baru memakai desimal aset', (tester) async {
    await boot();
    final group = AutoTransactionGroup(name: 'G', startDate: DateTime.now());
    app.storage.box<AutoTransactionGroup>().put(group);
    await open(tester, '/auto-transaction');
    app.router.push('/auto-transaction/items/add', extra: group);
    await tester.pumpAndSettle();
    await pick(tester, 'Select asset', 'Bank');
    await tester.enterText(field('itemAmount'), '12.50');
    await submit(tester, 'Save');
    expect(
      app.storage.box<AutoTransactionItem>().getAll().single.amountMinor,
      1250,
    );
  });

  testWidgets('transaksi tanpa kategori tanpa aset: pilihan aset terbatas', (
    tester,
  ) async {
    await boot();
    final orphan = Transaction(amountMinor: 900, type: 1, description: 'Lama');
    app.storage.box<Transaction>().put(orphan);
    await open(tester, '/transaction/edit', orphan);
    await tester.tap(find.text('Select asset').first);
    await tester.pumpAndSettle();
    expect(find.text('Dompet'), findsWidgets);
    expect(find.text('Bank'), findsNothing);
    expect(find.text('Koper'), findsNothing);
  });

  testWidgets('salin banyak: ganti ke aset mata uang lain', (tester) async {
    await boot();
    await open(tester, '/transaction/bulk-copy');
    await tester.tap(find.text('Select one or more transactions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nasi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byWidgetPredicate((w) => w is AppSearchableDropdown<Asset>),
        matching: find.byIcon(Icons.clear),
      ),
    );
    await tester.pumpAndSettle();
    await pick(tester, 'Select asset', 'Bank');
    expect(value(tester, 'amount'), isEmpty);
    await tester.enterText(field('amount'), '2.00');
    await submit(tester, 'Save 1 Transactions');
    final copy = app.storage.box<Transaction>().getAll().skip(3).single;
    expect((copy.asset.targetId, copy.amountMinor), (data.usd.id, 200));
  });

  testWidgets('kalender menandai total konversi', (tester) async {
    await boot();
    final now = DateTime.now();
    app.storage.box<Transaction>().put(
      Transaction(
        amountMinor: 150,
        type: 1,
        transactionDate: DateTime(now.year, now.month, now.day, 10),
      )..asset.target = data.usd,
    );
    await open(tester, '/');
    await tester.tap(find.text('Calendar').first);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(CalendarTransactionView),
        matching: find.textContaining('≈'),
      ),
      findsWidgets,
    );
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('kartu anggaran menandai pengeluaran konversi', (tester) async {
    await boot();
    final now = DateTime.now();
    app.storage.box<Transaction>().put(
      Transaction(
          amountMinor: 150,
          type: 1,
          transactionDate: DateTime(now.year, now.month, now.day, 10),
        )
        ..asset.target = data.usd
        ..category.target = data.food,
    );
    await open(tester, '/other');
    await tester.tap(find.text('Budget').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('≈ Rp 120.000 of'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('ubah batas anggaran USD dengan utama IDR', (tester) async {
    await boot();
    final budget = app.storage.box<Budget>().getAll().single
      ..currency = 'usd'
      ..amountLimitMinor = 1000;
    app.storage.box<Budget>().put(budget);
    await open(tester, '/budget/edit', budget);
    await tester.enterText(field('amountLimit'), '12.50');
    await submit(tester, 'Save Changes');
    expect(app.storage.box<Budget>().getAll().single.amountLimitMinor, 1250);
  });
}
