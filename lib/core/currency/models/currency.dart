import 'package:equatable/equatable.dart';

/// Supported currencies in the app
enum CurrencyCode { usd, idr, eur, gbp, jpy, sgd, myr, aud, cny, krw }

/// Mata uang yang didukung. Kurs tidak disimpan di sini
class Currency extends Equatable {
  final CurrencyCode code;
  final String symbol;
  final String name;
  final int decimalDigits;
  final String thousandSeparator;
  final String decimalSeparator;

  const Currency({
    required this.code,
    required this.symbol,
    required this.name,
    this.decimalDigits = 2,
    this.thousandSeparator = ',',
    this.decimalSeparator = '.',
  });

  @override
  List<Object?> get props => [
    code,
    symbol,
    name,
    decimalDigits,
    thousandSeparator,
    decimalSeparator,
  ];

  /// All supported currencies
  static const Map<CurrencyCode, Currency> currencies = {
    CurrencyCode.usd: Currency(
      code: CurrencyCode.usd,
      symbol: '\$',
      name: 'USD',
    ),
    CurrencyCode.idr: Currency(
      code: CurrencyCode.idr,
      symbol: 'Rp',
      name: 'IDR',
      decimalDigits: 0,
      thousandSeparator: '.',
      decimalSeparator: ',',
    ),
    CurrencyCode.eur: Currency(
      code: CurrencyCode.eur,
      symbol: '€',
      name: 'EUR',
      thousandSeparator: '.',
      decimalSeparator: ',',
    ),
    CurrencyCode.gbp: Currency(
      code: CurrencyCode.gbp,
      symbol: '£',
      name: 'GBP',
    ),
    CurrencyCode.jpy: Currency(
      code: CurrencyCode.jpy,
      symbol: '¥',
      name: 'JPY',
      decimalDigits: 0,
    ),
    CurrencyCode.sgd: Currency(
      code: CurrencyCode.sgd,
      symbol: 'S\$',
      name: 'SGD',
    ),
    CurrencyCode.myr: Currency(
      code: CurrencyCode.myr,
      symbol: 'RM',
      name: 'MYR',
    ),
    CurrencyCode.aud: Currency(
      code: CurrencyCode.aud,
      symbol: 'A\$',
      name: 'AUD',
    ),
    CurrencyCode.cny: Currency(
      code: CurrencyCode.cny,
      symbol: '¥',
      name: 'CNY',
    ),
    CurrencyCode.krw: Currency(
      code: CurrencyCode.krw,
      symbol: '₩',
      name: 'KRW',
      decimalDigits: 0,
    ),
  };

  static Currency getByCode(CurrencyCode code) => currencies[code]!;

  /// Get currency by name string
  static Currency? getByName(String name) {
    try {
      final code = CurrencyCode.values.firstWhere(
        (c) => c.name.toLowerCase() == name.toLowerCase(),
      );
      return getByCode(code);
    } catch (_) {
      return null;
    }
  }
}
