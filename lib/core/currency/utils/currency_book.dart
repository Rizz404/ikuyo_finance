import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/models/currency_marker.dart';
import 'package:ikuyo_finance/core/storage/data_version.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

/// Menentukan mata uang tiap data
class CurrencyBook {
  /// Untuk total; tidak mengubah arti nominal mana pun
  final CurrencyCode main;

  /// Mata uang data dari sebelum mata uang per aset: transaksi tanpa aset
  final CurrencyCode legacy;

  const CurrencyBook(this.main, this.legacy);

  factory CurrencyBook.read(Store store) {
    final codes = CurrencyCode.values.asNameMap();
    final marker = store.box<CurrencyMarker>().getAll().firstOrNull;
    final version = store.box<DataVersion>().getAll().firstOrNull;
    final main = codes[marker?.currency] ?? CurrencyCode.idr;
    return CurrencyBook(main, codes[version?.legacyCurrency] ?? main);
  }

  CurrencyCode of(Asset? asset) =>
      CurrencyCode.values.asNameMap()[asset?.currency] ?? legacy;

  CurrencyCode ofTransaction(Transaction transaction) =>
      of(transaction.asset.target);

  CurrencyCode ofBudget(Budget budget) =>
      CurrencyCode.values.asNameMap()[budget.currency] ?? main;

  static int digits(CurrencyCode code) =>
      Currency.getByCode(code).decimalDigits;
}
