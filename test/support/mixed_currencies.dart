// Data campuran IDR, USD, dan JPY untuk test bagian 8.
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/service/currency_migration_service.dart';
import 'package:ikuyo_finance/core/currency/utils/money.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';

/// 1 USD = 16.000 IDR = 160 JPY, supaya angkanya mudah diperiksa
ExchangeRates testRates([DateTime? fetchedAt]) => ExchangeRates(
  perUsd: const {
    CurrencyCode.usd: 1,
    CurrencyCode.idr: 16000,
    CurrencyCode.jpy: 160,
  },
  fetchedAt: fetchedAt ?? DateTime(2026, 12, 1, 9),
);

class MixedData {
  /// [day] dates the transactions; screens that show the current period need
  /// one in the current month.
  MixedData(this.storage, {CurrencyCode main = CurrencyCode.idr, DateTime? day})
    : day = day ?? DateTime(2026, 12, 10) {
    CurrencyMigrationService(storage).markStoredCurrency(main);
    food = Category(name: 'Makan', type: CategoryType.expense.index);
    salary = Category(name: 'Gaji', type: CategoryType.income.index);
    storage.box<Category>().putMany([food, salary]);

    // * Rp 100.000, $20,00, dan ¥3.000
    idr = _asset('Dompet', 'idr', 100000);
    usd = _asset('Bank', 'usd', 2000);
    jpy = _asset('Koper', 'jpy', 3000);

    // * Rp 32.000, $1,50 (≈ Rp 24.000), ¥400 (≈ Rp 40.000)
    lunch = _transaction(idr, 32000, 'Nasi');
    coffee = _transaction(usd, 150, 'Kopi');
    train = _transaction(jpy, 400, 'Kereta');

    budget = Budget(amountLimitMinor: 200000, currency: 'idr')
      ..category.target = food;
    storage.box<Budget>().put(budget);
  }

  final ObjectBoxStorage storage;
  final DateTime day;
  late final Category food, salary;
  late final Asset idr, usd, jpy;
  late final Transaction lunch, coffee, train;
  late final Budget budget;

  Asset _asset(String name, String currency, int opening) {
    final asset = Asset(
      name: name,
      type: 0,
      openingBalanceMinor: opening,
      currency: currency,
    );
    storage.box<Asset>().put(asset);
    return asset;
  }

  Transaction _transaction(Asset asset, int minor, String description) {
    final row =
        Transaction(
            amountMinor: minor,
            type: CategoryType.expense.index,
            description: description,
            transactionDate: day,
            occurredOn: day.toIso8601String().substring(0, 10),
            isAdjustment: false,
          )
          ..asset.target = asset
          ..category.target = food;
    storage.box<Transaction>().put(row);
    return row;
  }
}
