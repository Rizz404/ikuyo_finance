import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/models/currency_marker.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

/// Mata uang tempat nominal disimpan (penanda database), IDR kalau belum ada
Currency storedCurrency(Store store) {
  final marker = store.box<CurrencyMarker>().getAll().firstOrNull;
  final code = CurrencyCode.values.asNameMap()[marker?.currency];
  return Currency.getByCode(code ?? CurrencyCode.idr);
}
