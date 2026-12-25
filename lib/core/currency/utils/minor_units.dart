import 'dart:math';

/// Batas nominal server (10^15), supaya tetap aman dibaca JavaScript
const maxAmountMinor = 1000000000000000;

// * Di atas 2^53 double tidak lagi menyimpan setiap bilangan bulat
const _maxExactInteger = 9007199254740992;

/// Nominal `double` menjadi integer satuan terkecil, dibulatkan seperti
/// `toStringAsFixed`: menurut nilai biner yang sebenarnya, dan titik tengah
/// yang tepat menjauhi nol. Nilai yang tidak bisa dikonversi ditolak.
int amountToMinor(double amount, int decimalDigits) {
  final scaled = amount * pow(10, decimalDigits);
  if (!scaled.isFinite || scaled.abs() > _maxExactInteger) {
    throw ArgumentError.value(amount, 'amount', 'tidak bisa dikonversi');
  }
  return int.parse(
    amount.toStringAsFixed(decimalDigits).replaceFirst('.', ''),
  );
}

bool isWithinServerLimit(int minor) => minor.abs() <= maxAmountMinor;
