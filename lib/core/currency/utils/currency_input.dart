import 'dart:math';

import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';

/// Parse & format nominal yang diketik user di field currency.
/// ! Satu sumber kebenaran untuk formatter, parser, dan validator agar
/// ! separator ribuan/desimal tiap mata uang selalu konsisten (A08).
class CurrencyInput {
  CurrencyInput._();

  /// Mata uang default app (sama dengan default [CurrencyState])
  static Currency get defaultCurrency => Currency.getByCode(CurrencyCode.idr);

  /// Parse teks tampilan (mis. USD "1,234.56", EUR "1.234,56",
  /// IDR "1.000.000") menjadi angka. Null jika tidak valid.
  static double? parse(String? text, Currency currency) {
    if (text == null) return null;
    var value = text.trim();
    if (value.isEmpty) return null;

    value = value.replaceAll(currency.thousandSeparator, '');
    if (currency.decimalSeparator != '.') {
      value = value.replaceAll(currency.decimalSeparator, '.');
    }
    final parsed = double.tryParse(value);
    if (parsed == null || !parsed.isFinite) return null;
    return parsed;
  }

  /// Apakah nominal melewati batas server. Dihitung tanpa [amountToMinor],
  /// yang melempar galat untuk angka yang terlalu besar
  static bool isTooLarge(double amount, Currency currency) =>
      amount.abs() * pow(10, currency.decimalDigits) > maxAmountMinor;

  static final _pasted = RegExp(r"^(\D*)(\d(?:[\d.,'’\s]*\d)?)\D*$");

  /// Baca teks tempelan apa pun pemisahnya ("1,234.50", "1.234,50", "Rp 12,50")
  /// menjadi angka polos berdesimal '.'. Null kalau bukan satu angka.
  /// Yang bisa dibaca dua cara ("1,234") mengikuti pemisah mata uangnya, dan
  /// pecahan dibuang untuk mata uang tanpa desimal.
  static String? readPasted(String text, Currency currency) {
    final match = _pasted.firstMatch(text);
    if (match == null) return null;
    final prefix = match[1]!;
    final number = match[2]!.replaceAll(RegExp(r"['’\s]"), ' ');
    final sign = prefix.contains(RegExp('[-−]')) ? '-' : '';

    String? result(String whole, [String fraction = '']) {
      if (currency.decimalDigits > 0 && fraction.isNotEmpty) {
        return '$sign$whole.$fraction';
      }
      return whole.isEmpty ? null : '$sign$whole';
    }

    final separators = number.replaceAll(RegExp(r'\d'), '');
    if (separators.isEmpty) {
      // * ",50" adalah pecahan, tetapi titik pada "Rp.500" bukan
      return RegExp(r'(^|[^A-Za-z.,])[.,]$').hasMatch(prefix)
          ? result('', number)
          : result(number);
    }

    final last = separators[separators.length - 1];
    final cut = number.lastIndexOf(last);
    final whole = number.substring(0, cut);
    final fraction = number.substring(cut + 1);
    final bool isDecimal;
    if (last == ' ') {
      isDecimal = false;
    } else if (separators.length > 1) {
      isDecimal = last != separators[0];
    } else {
      final ambiguous = RegExp(r'^[1-9]\d{0,2}$').hasMatch(whole);
      isDecimal =
          fraction.length != 3 ||
          !ambiguous ||
          currency.decimalDigits > 0 && last != currency.thousandSeparator;
    }

    final grouped = isDecimal ? whole : number;
    if (!RegExp(r'^\d+$|^\d{1,3}([., ])\d{3}(\1\d{3})*$').hasMatch(grouped)) {
      return null;
    }
    final digits = grouped.replaceAll(RegExp(r'\D'), '');
    return isDecimal ? result(digits, fraction) : result(digits);
  }

  /// Isi kolom untuk nominal tersimpan
  static String formatMinor(int minor, Currency currency) =>
      formatAmount(minorToAmount(minor, currency.decimalDigits), currency);

  /// Format angka menjadi teks input (tanpa simbol) sesuai separator
  /// mata uang, dengan bagian desimal dipertahankan.
  static String formatAmount(double amount, Currency currency) {
    final fixed = amount.abs().toStringAsFixed(currency.decimalDigits);
    final parts = fixed.split('.');
    final intPart = groupThousands(parts[0], currency.thousandSeparator);
    final sign = amount < 0 ? '-' : '';
    if (parts.length < 2) return '$sign$intPart';
    return '$sign$intPart${currency.decimalSeparator}${parts[1]}';
  }

  /// Sisipkan separator ribuan pada string digit
  static String groupThousands(String digits, String separator) {
    if (digits.length <= 3) return digits;
    final buffer = StringBuffer();
    final offset = digits.length % 3;
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (i - offset) % 3 == 0) buffer.write(separator);
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}
