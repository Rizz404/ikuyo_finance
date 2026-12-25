// Tempat yang membaca item dan template lewat relasi (bukan lewat query
// repository), serta jalur yang menulis ke semua baris.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/storage/database_seeder.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/services/transaction_type_backfill.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApp app;
  late Asset asset;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      StorageKeys.currency: 'idr',
      'cached_exchange_rates': '{"usd":1.0,"idr":16800.0,"eur":0.85}',
      'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    rootBundle.clear();
    app = await TestApp.boot();
    asset = Asset(name: 'Wallet', type: AssetType.cash.index, balance: 1000);
    app.storage.box<Asset>().put(asset);
  });
  tearDown(() => app.close());

  Transaction tx(String description, {DateTime? deletedAt}) {
    final t = Transaction(
      amount: 100,
      type: 1,
      description: description,
      transactionDate: DateTime.now(),
      deletedAt: deletedAt,
    )..asset.target = asset;
    app.storage.box<Transaction>().put(t);
    return t;
  }

  AutoTransactionGroup group() {
    final g = AutoTransactionGroup(name: 'Bills', startDate: DateTime.now());
    app.storage.box<AutoTransactionGroup>().put(g);
    return g;
  }

  AutoTransactionItem item(
    AutoTransactionGroup g,
    Transaction template, {
    DateTime? deletedAt,
    int sortOrder = 0,
  }) {
    final i = AutoTransactionItem(deletedAt: deletedAt, sortOrder: sortOrder)
      ..group.target = g
      ..transaction.target = template;
    app.storage.box<AutoTransactionItem>().put(i);
    return i;
  }

  Future<void> open(
    WidgetTester tester,
    String location, [
    Object? extra,
  ]) async {
    await tester.pumpWidget(app.build());
    await tester.pumpAndSettle();
    app.router.push(location, extra: extra);
    await tester.pumpAndSettle();
  }

  testWidgets('daftar grup: item terhapus tidak dihitung', (tester) async {
    final g = group();
    item(g, tx('Listrik'));
    item(g, tx('Air'), deletedAt: DateTime.now());

    await open(tester, '/auto-transaction');

    expect(find.text('Listrik'), findsOneWidget);
    expect(find.text('Air'), findsNothing);
    expect(find.textContaining('2 item'), findsNothing);
  });

  testWidgets('daftar grup: template terhapus tidak ditampilkan', (
    tester,
  ) async {
    item(group(), tx('Listrik', deletedAt: DateTime.now()));

    await open(tester, '/auto-transaction');

    expect(find.text('Bills'), findsOneWidget);
    expect(find.text('Listrik'), findsNothing);
  });

  testWidgets('daftar item: item dan template terhapus tidak ditampilkan', (
    tester,
  ) async {
    final g = group();
    item(g, tx('Listrik', deletedAt: DateTime.now()));
    item(g, tx('Air'), deletedAt: DateTime.now());

    await open(tester, '/auto-transaction/items', g);

    expect(find.text('Unnamed Transaction'), findsOneWidget);
    expect(find.text('Listrik'), findsNothing);
    expect(find.text('Air'), findsNothing);
  });

  testWidgets('ubah item: template terhapus tidak terpilih', (tester) async {
    final g = group();
    final i = item(g, tx('Listrik', deletedAt: DateTime.now()));

    await open(tester, '/auto-transaction/items/edit', {'group': g, 'item': i});

    expect(find.text('Listrik'), findsNothing);
  });

  testWidgets('ubah grup: sakelar samakan nama hanya melihat item hidup', (
    tester,
  ) async {
    final g = group();
    item(g, tx('Listrik'));
    item(g, tx('Air'), deletedAt: DateTime.now());

    await open(tester, '/auto-transaction/edit', g);
    final toggle = find.byIcon(Icons.link);
    expect(toggle, findsOneWidget);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    expect(find.text('Listrik'), findsOneWidget);
  });

  test('urut ulang tidak menyentuh item terhapus', () async {
    final g = group();
    final live = item(g, tx('A'));
    final gone = item(g, tx('B'), deletedAt: DateTime.now(), sortOrder: 7);

    await app.autoTransactionRepository
        .reorderItems(groupUlid: g.ulid, orderedUlids: [gone.ulid, live.ulid])
        .run();

    final box = app.storage.box<AutoTransactionItem>();
    expect(box.get(gone.id)!.sortOrder, 7);
    expect(box.get(live.id)!.sortOrder, 1);
  });

  // * Konversi dan backfill sengaja menyentuh semua baris: baris terhapus harus
  // * tetap satu mata uang dan satu aturan arah dengan baris lainnya
  test('konversi mata uang ikut mengonversi baris terhapus', () async {
    final t = tx('Lama', deletedAt: DateTime.now());
    app.storage.box<Budget>().put(
      Budget(amountLimit: 16800, deletedAt: DateTime.now()),
    );
    final service = CurrencyMigrationService(app.storage);
    service.markStoredCurrency(CurrencyCode.idr);

    await service.migrateAllData(
      fromCurrency: CurrencyCode.idr,
      toCurrency: CurrencyCode.usd,
    );

    final stored = app.storage.box<Transaction>().get(t.id)!;
    expect(stored.amount, lessThan(100));
    expect(stored.deletedAt, isNotNull);
    expect(app.storage.box<Budget>().getAll().single.amountLimit, lessThan(2));
  });

  test('backfill arah tidak menghidupkan baris terhapus', () {
    final t = Transaction(amount: 1, deletedAt: DateTime.now())
      ..asset.target = asset;
    app.storage.box<Transaction>().put(t);

    TransactionTypeBackfill(app.storage).run();

    final stored = app.storage.box<Transaction>().get(t.id)!;
    expect(stored.type, CategoryType.income.index);
    expect(stored.deletedAt, isNotNull);
  });

  test('seeder tidak mengisi ulang data bawaan yang sudah dihapus', () async {
    app.storage.box<Category>().put(
      Category(name: 'Gaji', type: 0, deletedAt: DateTime.now()),
    );

    await DatabaseSeeder(app.storage).seedAll();

    expect(app.storage.box<Category>().count(), 1);
    expect(app.storage.box<Asset>().count(), 1);
  });

  // * Perilaku saat ini: impor mengganti seluruh isi, termasuk penanda hapus
  test('impor backup membuang baris terhapus bersama data lama', () async {
    tx('Hidup');
    tx('Hapus', deletedAt: DateTime.now());
    CurrencyMigrationService(app.storage).markStoredCurrency(CurrencyCode.idr);
    final data = (await app.backupRepository.exportData().run())
        .getOrElse((f) => throw Exception(f.message))
        .data!;

    await app.backupRepository.importData(data).run();

    final rows = app.storage.box<Transaction>().getAll();
    expect(rows.map((t) => t.description), ['Hidup']);
  });
}
