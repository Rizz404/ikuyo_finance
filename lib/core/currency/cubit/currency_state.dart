part of 'currency_cubit.dart';

class CurrencyState extends Equatable {
  /// Mata uang utama
  final CurrencyCode currentCurrency;

  /// Mata uang data tanpa aset; null berarti sama dengan utama
  final CurrencyCode? legacyCurrency;

  /// Null selama kurs belum pernah berhasil diambil
  final ExchangeRates? rates;
  final bool isLoadingRates;

  const CurrencyState({
    this.currentCurrency = CurrencyCode.idr,
    this.legacyCurrency,
    this.rates,
    this.isLoadingRates = false,
  });

  /// Get current Currency object
  Currency get currency => Currency.getByCode(currentCurrency);

  CurrencyState copyWith({
    CurrencyCode? currentCurrency,
    CurrencyCode? Function()? legacyCurrency,
    ExchangeRates? rates,
    bool? isLoadingRates,
  }) {
    return CurrencyState(
      currentCurrency: currentCurrency ?? this.currentCurrency,
      legacyCurrency: legacyCurrency == null
          ? this.legacyCurrency
          : legacyCurrency(),
      rates: rates ?? this.rates,
      isLoadingRates: isLoadingRates ?? this.isLoadingRates,
    );
  }

  @override
  List<Object?> get props => [
    currentCurrency,
    legacyCurrency,
    rates,
    isLoadingRates,
  ];
}
