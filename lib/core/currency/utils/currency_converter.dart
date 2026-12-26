import 'package:intl/intl.dart';

import 'package:ikuyo_finance/core/currency/models/currency.dart';

/// Format nominal. Konversi ada di `money.dart`
class CurrencyConverter {
  CurrencyConverter._();

  /// Get locale string for currency formatting
  static String _getLocale(CurrencyCode code) {
    return switch (code) {
      CurrencyCode.idr => 'id_ID',
      CurrencyCode.jpy => 'ja_JP',
      CurrencyCode.krw => 'ko_KR',
      CurrencyCode.cny => 'zh_CN',
      CurrencyCode.eur => 'de_DE',
      CurrencyCode.gbp => 'en_GB',
      CurrencyCode.aud => 'en_AU',
      CurrencyCode.sgd => 'en_SG',
      CurrencyCode.myr => 'ms_MY',
      _ => 'en_US',
    };
  }

  /// Format amount with currency symbol and locale-aware formatting
  /// * IDR: Rp 12.000,00 (uses . for thousands, , for decimals)
  /// * USD: $12,000.00 (uses , for thousands, . for decimals)
  static String format({
    required double amount,
    required Currency currency,
    bool showSymbol = true,
    bool compact = false,
  }) {
    final locale = _getLocale(currency.code);
    final symbol = showSymbol ? '${currency.symbol} ' : '';

    if (compact) {
      final formatter = NumberFormat.compact(locale: locale);
      return '$symbol${formatter.format(amount)}';
    }

    final formatter = NumberFormat.currency(
      locale: locale,
      symbol: '',
      decimalDigits: currency.decimalDigits,
    );

    return '$symbol${formatter.format(amount)}';
  }

  /// Format amount with currency code
  static String formatByCode({
    required double amount,
    required CurrencyCode code,
    bool showSymbol = true,
    bool compact = false,
  }) {
    return format(
      amount: amount,
      currency: Currency.getByCode(code),
      showSymbol: showSymbol,
      compact: compact,
    );
  }
}
