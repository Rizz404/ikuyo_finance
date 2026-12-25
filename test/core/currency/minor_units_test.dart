import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';

void main() {
  test('jumlah desimal tiap mata uang sama dengan aturan server', () {
    const zeroDecimals = {CurrencyCode.idr, CurrencyCode.jpy, CurrencyCode.krw};
    for (final code in CurrencyCode.values) {
      expect(
        Currency.currencies[code]!.decimalDigits,
        zeroDecimals.contains(code) ? 0 : 2,
        reason: code.name,
      );
    }
  });

  group('amountToMinor', () {
    test('mengonversi nominal biasa', () {
      expect(amountToMinor(15000, 0), 15000);
      expect(amountToMinor(15, 2), 1500);
      expect(amountToMinor(739.63, 2), 73963);
    });

    test('membulatkan titik tengah yang tepat menjauhi nol', () {
      expect(amountToMinor(0.5, 0), 1);
      expect(amountToMinor(2.5, 0), 3);
      expect(amountToMinor(1500.5, 0), 1501);
      expect(amountToMinor(0.125, 2), 13);
    });

    test('membulatkan menurut nilai biner, bukan teks desimalnya', () {
      // * 6.475 dan 1.005 tersimpan sedikit di bawah titik tengah
      expect(amountToMinor(6.475, 2), 647);
      expect(amountToMinor(1.005, 2), 100);
    });

    test('selisih yang diketahui dengan angka di layar', () {
      // * Layar menampilkan 7.59 karena 7.585 * 100 menjadi tepat 758.5,
      // * sedangkan nilai binernya 7.58499999999999996
      expect(amountToMinor(7.585, 2), 758);
    });

    test('nilai negatif simetris dengan nilai positif', () {
      expect(amountToMinor(-1387000, 0), -1387000);
      expect(amountToMinor(-0.5, 0), -1);
      expect(amountToMinor(-0.125, 2), -13);
      expect(amountToMinor(-6.475, 2), -647);
      expect(amountToMinor(-1.005, 2), -100);
      expect(amountToMinor(-505.41999999999996, 2), -50542);
    });

    test('membuang sisa double seperti 0.1 + 0.2', () {
      expect(amountToMinor(0.1 + 0.2, 2), 30);
      expect(
        amountToMinor(0.1, 2) + amountToMinor(0.2, 2),
        amountToMinor(0.1 + 0.2, 2),
      );
    });

    test('bisa menghasilkan nol', () {
      expect(amountToMinor(0, 2), 0);
      expect(amountToMinor(0.1 + 0.2, 0), 0);
      expect(amountToMinor(0.004, 2), 0);
      expect(amountToMinor(-0.004, 2), 0);
    });

    test('menolak NaN dan tak hingga', () {
      for (final value in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(() => amountToMinor(value, 0), throwsArgumentError);
      }
    });

    test('menolak nilai yang tidak bisa disimpan dengan tepat', () {
      expect(amountToMinor(9007199254740992, 0), 9007199254740992);
      expect(() => amountToMinor(9007199254740994, 0), throwsArgumentError);
      expect(() => amountToMinor(-1e17, 0), throwsArgumentError);
      expect(() => amountToMinor(1e308, 2), throwsArgumentError);
    });
  });

  test('batas server adalah 10^15 ke dua arah', () {
    expect(isWithinServerLimit(amountToMinor(1e15, 0)), isTrue);
    expect(isWithinServerLimit(amountToMinor(-1e15, 0)), isTrue);
    expect(isWithinServerLimit(amountToMinor(1e13, 2)), isTrue);
    expect(isWithinServerLimit(maxAmountMinor + 1), isFalse);
    expect(isWithinServerLimit(-maxAmountMinor - 1), isFalse);
  });
}
