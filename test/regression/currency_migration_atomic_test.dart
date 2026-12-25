// Regression: CORE-5 / A09. Konversi massal sudah dibuang; mata uang hanya bisa
// diganti selama belum ada nominal, sehingga nominal tidak pernah berubah arti.
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/stored_currency.dart';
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

  CurrencyCode stored() => storedCurrency(store.storage.store).code;

  final amounts = <String, void Function()>{
    'saldo awal aset': () => store.storage.box<Asset>().put(
      Asset(name: 'A', type: 0, openingBalanceMinor: 168000, currency: 'idr'),
    ),
    'transaksi': () =>
        store.storage.box<Transaction>().put(Transaction(amountMinor: 16800)),
    'anggaran': () => store.storage.box<Budget>().put(
      Budget(amountLimitMinor: 33600, currency: 'idr'),
    ),
    'item otomatis': () => store.storage.box<AutoTransactionItem>().put(
      AutoTransactionItem(amountMinor: 500),
    ),
  };

  for (final MapEntry(key: name, value: seed) in amounts.entries) {
    test('dikunci kalau sudah ada $name', () {
      seed();

      expect(service.changeCurrency(CurrencyCode.usd), isFalse);
      expect(stored(), CurrencyCode.idr);
    });
  }

  test('tanpa nominal: penanda, aset, dan anggaran ikut berganti', () {
    store.storage.box<Asset>().put(
      Asset(name: 'A', type: 0, openingBalanceMinor: 0, currency: 'idr'),
    );
    store.storage.box<Budget>().put(
      Budget(amountLimitMinor: 100, currency: 'idr', deletedAt: DateTime.now()),
    );

    expect(service.changeCurrency(CurrencyCode.usd), isTrue);

    expect(stored(), CurrencyCode.usd);
    expect(store.storage.box<Asset>().getAll().single.currency, 'usd');
    final budget = store.storage.box<Budget>().getAll().single;
    expect(budget.currency, 'usd');
    expect(budget.amountLimitMinor, 100);
  });
}
