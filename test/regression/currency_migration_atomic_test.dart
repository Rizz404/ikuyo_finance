// Regression: CORE-5 / A09. Nominal tidak pernah berubah arti: mengganti mata
// uang utama tidak menyentuh nominal, aset, atau anggaran apa pun.
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/storage/data_version.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';

import '../support/objectbox_test_store.dart';
import '../support/test_logger.dart';

void main() {
  setUpAll(bootstrapTestLogger);

  late ObjectBoxTestStore store;
  late CurrencyMigrationService service;
  setUp(() async {
    store = await ObjectBoxTestStore.open();
    service = CurrencyMigrationService(store.storage)
      ..markStoredCurrency(CurrencyCode.idr);
  });
  tearDown(() => store.close());

  CurrencyBook book() => CurrencyBook.read(store.storage.store);

  test('mengganti mata uang utama tidak mengubah data apa pun', () {
    final asset = Asset(
      name: 'A',
      type: 0,
      openingBalanceMinor: 168000,
      currency: 'idr',
    );
    store.storage.box<Asset>().put(asset);
    store.storage.box<Transaction>().put(
      Transaction(amountMinor: 16800)..asset.target = asset,
    );
    store.storage.box<Budget>().put(
      Budget(amountLimitMinor: 33600, currency: 'idr'),
    );
    store.storage.box<AutoTransactionItem>().put(
      AutoTransactionItem(amountMinor: 500)..asset.target = asset,
    );

    for (final code in CurrencyCode.values) {
      service.changeCurrency(code);
    }
    service.changeCurrency(CurrencyCode.usd);

    expect(book().main, CurrencyCode.usd);
    // * Data tanpa aset tetap dibaca dalam mata uang lamanya
    expect(book().legacy, CurrencyCode.idr);
    final stored = store.storage.box<Asset>().getAll().single;
    expect(stored.currency, 'idr');
    expect(stored.openingBalanceMinor, 168000);
    expect(store.storage.box<Budget>().getAll().single.currency, 'idr');
    expect(store.storage.box<Budget>().getAll().single.amountLimitMinor, 33600);
    expect(store.storage.box<Transaction>().getAll().single.amountMinor, 16800);
    expect(
      store.storage.box<AutoTransactionItem>().getAll().single.amountMinor,
      500,
    );
  });

  test('mata uang data lama dari migrasi tidak ikut berganti', () {
    store.storage.box<DataVersion>().removeAll();
    store.storage.box<DataVersion>().put(
      DataVersion(version: 1, legacyCurrency: 'usd'),
    );

    service.changeCurrency(CurrencyCode.jpy);

    expect(book().main, CurrencyCode.jpy);
    expect(book().legacy, CurrencyCode.usd);
  });

  test('aset kosong tanpa riwayat hanya berubah atas permintaan', () {
    final empty = Asset(name: 'Kosong', type: 0, currency: 'idr')
      ..openingBalanceMinor = 0;
    final filled = Asset(name: 'Isi', type: 0, currency: 'idr')
      ..openingBalanceMinor = 5;
    final used = Asset(name: 'Pernah', type: 0, currency: 'idr')
      ..openingBalanceMinor = 0;
    store.storage.box<Asset>().putMany([empty, filled, used]);
    // * Transaksi terhapus tetap riwayat
    store.storage.box<Transaction>().put(
      Transaction(amountMinor: 1, deletedAt: DateTime.now())
        ..asset.target = used,
    );

    service.changeCurrency(CurrencyCode.usd);
    expect(
      [for (final a in service.emptyAssetsNotIn(CurrencyCode.usd)) a.name],
      ['Kosong'],
    );
    service.useCurrencyForEmptyAssets(CurrencyCode.usd);

    expect(
      {for (final a in store.storage.box<Asset>().getAll()) a.name: a.currency},
      {'Kosong': 'usd', 'Isi': 'idr', 'Pernah': 'idr'},
    );
  });
}
