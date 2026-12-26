import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:ikuyo_finance/core/currency/cubit/currency_cubit.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_converter.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/core/currency/utils/money.dart';

/// Setiap nominal diformat menurut mata uangnya sendiri, bukan mata uang utama
extension CurrencyContextExtension on BuildContext {
  CurrencyState get _money => read<CurrencyCubit>().state;

  CurrencyCode get mainCurrency => _money.currentCurrency;

  CurrencyCode get legacyCurrency =>
      _money.legacyCurrency ?? _money.currentCurrency;

  /// Mata uang dari kode di aset; kosong (tanpa aset) berarti data lama
  CurrencyCode currencyOf(String? code) =>
      CurrencyCode.values.asNameMap()[code] ?? legacyCurrency;

  double amountOf(int? minor, CurrencyCode code) =>
      minorToAmount(minor ?? 0, Currency.getByCode(code).decimalDigits);

  String formatMoney(
    double amount,
    CurrencyCode code, {
    bool compact = false,
  }) => CurrencyConverter.format(
    amount: amount,
    currency: Currency.getByCode(code),
    compact: compact,
  );

  String formatMinor(int? minor, CurrencyCode code) =>
      formatMoney(amountOf(minor, code), code);

  /// Total dalam mata uang utama
  MoneyTotal totalOf(MoneyBag bag) => bag.total(mainCurrency, _money.rates);

  /// Ditandai "≈" kalau dikonversi; per mata uang kalau kursnya tidak ada.
  /// [sign] ('+'/'-') menempel di tiap nominal; [net] mengambil tandanya dari
  /// angkanya sendiri. Nol tidak bertanda
  String formatTotal(MoneyTotal total, {String sign = '', bool net = false}) {
    String money(double value, CurrencyCode code, {bool keepMinus = false}) {
      final zero = formatMoney(0, code);
      if (formatMoney(value.abs(), code) == zero) return zero;
      if (!net) return '$sign${formatMoney(value, code)}';
      // * Saldo minus satu mata uang tetap seperti format biasa
      if (keepMinus && value < 0) return formatMoney(value, code);
      return '${value < 0 ? '-' : '+'}${formatMoney(value.abs(), code)}';
    }

    final amount = total.amount;
    if (amount == null) {
      return total.parts.entries
          .map((p) => money(amountOf(p.value, p.key), p.key))
          .join(' · ');
    }
    final text = money(amount, total.currency, keepMinus: !total.estimated);
    return total.estimated ? '≈ $text' : text;
  }
}
