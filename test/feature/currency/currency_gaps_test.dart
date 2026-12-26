// Celah yang ditemukan uji mutasi bagian 8: desimal, urutan, dan mata uang lama.

import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/storage/data_version.dart';
import 'package:ikuyo_finance/features/budget/models/create_budget_params.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/asset/models/get_assets_params.dart';
import 'package:ikuyo_finance/features/asset/repositories/asset_repository_impl.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/budget/models/get_budgets_params.dart';
import 'package:ikuyo_finance/features/budget/repositories/budget_repository_impl.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/models/update_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/repositories/transaction_repository_impl.dart';

import '../../support/fake_app_file_storage.dart';
import '../../support/mixed_currencies.dart';
import '../../support/objectbox_test_store.dart';
import '../../support/test_logger.dart';

T _data<T>(dynamic either) =>
    either.getOrElse((f) => throw Exception(f.message)).data as T;

void main() {
  setUpAll(bootstrapTestLogger);

  late ObjectBoxTestStore store;
  late MixedData data;
  ExchangeRates? rates;

  setUp(() async {
    store = await ObjectBoxTestStore.open();
    data = MixedData(store.storage);
    rates = testRates();
  });
  tearDown(() => store.close());

  TransactionRepositoryImpl transactions() =>
      TransactionRepositoryImpl(store.storage, () => rates);
  BudgetRepositoryImpl budgets() =>
      BudgetRepositoryImpl(store.storage, () => rates);
  Transaction reload(Transaction t) =>
      store.storage.box<Transaction>().get(t.id)!;

  test('anggaran baru memakai desimal mata uang pilihannya', () async {
    final food = Category(name: 'Lain', type: CategoryType.expense.index);
    store.storage.box<Category>().put(food);
    final made = _data<Budget>(
      await budgets()
          .createBudget(
            CreateBudgetParams(
              categoryUlid: food.ulid,
              amountLimit: 12.5,
              currency: CurrencyCode.usd,
            ),
          )
          .run(),
    );
    expect((made.currency, made.amountLimitMinor), ('usd', 1250));
  });

  test('transaksi tanpa aset dibaca dalam mata uang lama', () async {
    store.storage.box<DataVersion>().removeAll();
    store.storage.box<DataVersion>().put(
      DataVersion(version: 1, legacyCurrency: 'idr'),
    );
    CurrencyMigrationService(store.storage).changeCurrency(CurrencyCode.usd);
    final orphan = Transaction(amountMinor: 900, type: 1, description: 'Lama');
    store.storage.box<Transaction>().put(orphan);
    // * Tidak boleh dipindah ke aset USD tanpa nominal baru, dan tidak boleh
    // * dianggap USD
    final moved = await transactions()
        .updateTransaction(
          UpdateTransactionParams(
            ulid: orphan.ulid,
            assetUlid: data.usd.ulid,
            amount: 1,
            amountCurrency: CurrencyCode.usd,
          ),
        )
        .run();
    expect(moved.isLeft(), isTrue);
    expect(reload(orphan).amountMinor, 900);
    expect(reload(orphan).asset.targetId, 0);
  });

  test('anggaran terhapus tidak membuat data dianggap campuran', () {
    CurrencyMigrationService(store.storage).changeCurrency(CurrencyCode.idr);
    for (final a in [data.usd, data.jpy]) {
      store.storage.box<Asset>().put(
        store.storage.box<Asset>().get(a.id)!..deletedAt = DateTime.now(),
      );
    }
    store.storage.box<Budget>().put(
      Budget(amountLimitMinor: 1, currency: 'usd', deletedAt: DateTime.now()),
    );
    expect(
      CurrencyMigrationService(store.storage).hasOtherCurrencies(),
      isFalse,
    );
  });

  test('jadwal yang transaksinya sudah dihapus tidak dibukukan lagi', () async {
    final row = Transaction(
      amountMinor: 1,
      ulid: 'FIXED',
      deletedAt: DateTime.now(),
    );
    store.storage.box<Transaction>().put(row);
    expect(transactions().transactionExistsSync('FIXED'), isTrue);
  });

  test('anggaran campuran diurutkan menurut nilai konversi', () async {
    // * $20,00 = 320.000 di atas 200.000, walau angka mentahnya lebih kecil
    store.storage.box<Budget>().put(
      Budget(amountLimitMinor: 2000, currency: 'usd'),
    );
    final list = _data<List<Budget>>(
      await budgets()
          .getBudgets(
            const GetBudgetsParams(
              sortBy: BudgetSortBy.amountLimit,
              sortOrder: BudgetSortOrder.descending,
            ),
          )
          .run(),
    );
    expect([for (final b in list) b.currency], ['usd', 'idr']);
  });

  test('filter saldo memakai desimal mata uang utama USD', () async {
    final only = await ObjectBoxTestStore.open();
    addTearDown(only.close);
    CurrencyMigrationService(only.storage).markStoredCurrency(CurrencyCode.usd);
    only.storage.box<Asset>().putMany([
      Asset(name: 'kecil', type: 0, openingBalanceMinor: 900, currency: 'usd'),
      Asset(name: 'besar', type: 0, openingBalanceMinor: 1100, currency: 'usd'),
    ]);
    final list = _data<List<Asset>>(
      await AssetRepositoryImpl(
        only.storage,
        FakeAppFileStorage(),
      ).getAssets(const GetAssetsParams(limit: 10, minBalance: 10)).run(),
    );
    expect([for (final a in list) a.name], ['besar']);
  });

  test('filter batas anggaran memakai desimal mata uang utama USD', () async {
    final only = await ObjectBoxTestStore.open();
    addTearDown(only.close);
    CurrencyMigrationService(only.storage).markStoredCurrency(CurrencyCode.usd);
    only.storage.box<Budget>().putMany([
      Budget(amountLimitMinor: 900, currency: 'usd'),
      Budget(amountLimitMinor: 1100, currency: 'usd'),
    ]);
    final list = _data<List<Budget>>(
      await BudgetRepositoryImpl(
        only.storage,
      ).getBudgets(const GetBudgetsParams(minAmountLimit: 10)).run(),
    );
    expect([for (final b in list) b.amountLimitMinor], [1100]);
  });
}
