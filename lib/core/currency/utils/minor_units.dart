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
    // ! Tanpa nilainya: pesan galat masuk log
    throw ArgumentError('nominal tidak bisa dikonversi');
  }
  return int.parse(amount.toStringAsFixed(decimalDigits).replaceFirst('.', ''));
}

/// Kebalikan [amountToMinor], hanya untuk ditampilkan atau diisikan ke formulir
double minorToAmount(int minor, int decimalDigits) =>
    minor / pow(10, decimalDigits);

bool isWithinServerLimit(int minor) => minor.abs() <= maxAmountMinor;

/// Apakah [amount] punya desimal lebih banyak daripada mata uangnya.
/// Toleransinya beberapa ulp saja: sisa hitungan double bukan desimal
/// tambahan, tetapi setengah rupiah pada nominal triliunan tetap terhitung
bool hasExcessDecimals(double amount, int decimalDigits) {
  final scaled = amount * pow(10, decimalDigits);
  if (!scaled.isFinite) return false;
  return (scaled - scaled.roundToDouble()).abs() >
      max(1e-6, scaled.abs() * 4.5e-16);
}
