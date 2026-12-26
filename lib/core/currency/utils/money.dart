import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';

/// Kurs terhadap USD dari pengambilan yang berhasil; tidak ada kurs bawaan
class ExchangeRates extends Equatable {
  final Map<CurrencyCode, double> perUsd;
  final DateTime fetchedAt;

  const ExchangeRates({required this.perUsd, required this.fetchedAt});

  /// Null kalau kurs salah satunya tidak ada
  double? convert(double amount, CurrencyCode from, CurrencyCode to) {
    if (from == to) return amount;
    final source = perUsd[from], target = perUsd[to];
    if (source == null || target == null || source <= 0 || target <= 0) {
      return null;
    }
    return amount / source * target;
  }

  @override
  List<Object?> get props => [perUsd, fetchedAt];
}

typedef RateReader = ExchangeRates? Function();

/// Jumlah dari nominal yang bisa berbeda mata uang
class MoneyTotal extends Equatable {
  final CurrencyCode currency;

  /// Dalam [currency]; null kalau butuh kurs yang tidak ada
  final double? amount;

  /// Ada yang dikonversi
  final bool estimated;

  /// Per mata uang asal dalam satuan terkecil, tanpa yang nol
  final Map<CurrencyCode, int> parts;

  const MoneyTotal({
    required this.currency,
    this.amount,
    this.estimated = false,
    this.parts = const {},
  });

  @override
  List<Object?> get props => [currency, amount, estimated, parts];
}

/// Dijumlah dulu sebagai integer per mata uang, baru dikonversi
class MoneyBag {
  final _minor = <CurrencyCode, int>{};

  void add(CurrencyCode code, int minor) =>
      _minor[code] = (_minor[code] ?? 0) + minor;

  MoneyTotal total(CurrencyCode target, ExchangeRates? rates) {
    final parts = {
      for (final code in [
        target,
        ...CurrencyCode.values.where((c) => c != target),
      ])
        if ((_minor[code] ?? 0) != 0) code: _minor[code]!,
    };
    double major(CurrencyCode code, int minor) =>
        minorToAmount(minor, Currency.getByCode(code).decimalDigits);

    if (parts.keys.every((code) => code == target)) {
      return MoneyTotal(
        currency: target,
        amount: major(target, parts[target] ?? 0),
        parts: parts,
      );
    }
    double? sum = 0;
    for (final MapEntry(key: code, value: minor) in parts.entries) {
      final converted = rates?.convert(major(code, minor), code, target);
      sum = converted == null || sum == null ? null : sum + converted;
    }
    return MoneyTotal(
      currency: target,
      amount: sum,
      estimated: sum != null,
      parts: parts,
    );
  }
}

/// Filter dan urutan nominal untuk data campuran. [min] dan [max] dalam [main].
/// Dengan kurs, yang dibandingkan nilai konversinya. Tanpa kurs, baris
/// dikelompokkan per mata uang (utama dulu) dan hanya kelompok utama yang
/// difilter. [descending] null berarti urutannya dibiarkan
List<T> arrangeByAmount<T>(
  List<T> rows, {
  required CurrencyCode Function(T row) currencyOf,
  required int Function(T row) minorOf,
  required CurrencyCode main,
  required ExchangeRates? rates,
  double? min,
  double? max,
  bool? descending,
  required int Function(T a, T b) tieBreak,
}) {
  double major(T row) => minorToAmount(
    minorOf(row),
    Currency.getByCode(currencyOf(row)).decimalDigits,
  );
  final convertible = rows.every(
    (r) => rates?.convert(1, currencyOf(r), main) != null,
  );
  final allMain = rows.every((r) => currencyOf(r) == main);
  final comparable = convertible || allMain;

  double value(T row) => currencyOf(row) == main || !comparable
      ? major(row)
      : rates!.convert(major(row), currencyOf(row), main)!;
  int rank(T row) {
    if (comparable) return 0;
    final code = currencyOf(row);
    return code == main ? 0 : code.index + 1;
  }

  // * Sisa hitungan double tidak boleh membuang baris tepat di batasnya, jadi
  // * keduanya dibandingkan dalam satuan terkecil mata uang utama
  final scale = math.pow(10, Currency.getByCode(main).decimalDigits);
  double units(double amount) => (amount * scale).roundToDouble();

  final kept = [
    for (final row in rows)
      if ((!comparable && currencyOf(row) != main) ||
          ((min == null || units(value(row)) >= units(min)) &&
              (max == null || units(value(row)) <= units(max))))
        row,
  ];
  if (descending != null) {
    kept.sort((a, b) {
      final group = rank(a).compareTo(rank(b));
      if (group != 0) return group;
      final order = value(a).compareTo(value(b));
      if (order == 0) return tieBreak(a, b);
      return descending ? -order : order;
    });
  }
  return kept;
}
