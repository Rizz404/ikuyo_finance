// Isi sel: nominal berupa angka, tanggal berupa tanggal, teks tetap teks.
import 'dart:convert';
import 'dart:io';

import 'package:excel_community/excel_community.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/export/models/export_params.dart';
import 'package:ikuyo_finance/features/export/repositories/export_repository_impl.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';

import '../../../support/objectbox_test_store.dart';
import '../../../support/test_logger.dart';
import '../../../support/xlsx_cells.dart';

/// Label asli dari file terjemahan, seperti yang dikirim layar ekspor
Map<String, String> _labels(String tag) {
  final json = jsonDecode(
    File('assets/translations/$tag.json').readAsStringSync(),
  );
  final excel =
      (json as Map<String, dynamic>)['export']['excel'] as Map<String, dynamic>;
  return {
    'locale': tag.split('-').first,
    for (final MapEntry(key: group, value: entries) in excel.entries)
      for (final MapEntry(:key, :value) in (entries as Map).entries)
        '$group.$key': value as String,
  };
}

/// Nomor seri tanggal Excel
double _serial(DateTime date) =>
    DateTime.utc(
      date.year,
      date.month,
      date.day,
      date.hour,
      date.minute,
    ).difference(DateTime.utc(1899, 12, 30)).inMinutes /
    (24 * 60);

void main() {
  setUpAll(bootstrapTestLogger);

  late ObjectBoxTestStore store;
  late Directory dir;

  setUp(() async {
    store = await ObjectBoxTestStore.open();
    dir = Directory.systemTemp.createTempSync('ikuyo_cells_');
  });

  tearDown(() {
    store.close();
    dir.deleteSync(recursive: true);
  });

  final createdAt = DateTime(2026, 5, 2, 13, 45);

  Asset asset(String name, CurrencyCode currency, {int opening = 0}) {
    final asset = Asset(name: name, type: 0, currency: currency.name)
      ..openingBalanceMinor = opening
      ..createdAt = createdAt;
    store.storage.box<Asset>().put(asset);
    return asset;
  }

  Category category(String name, CategoryType type) {
    final category = Category(name: name, type: type.index)
      ..createdAt = createdAt;
    store.storage.box<Category>().put(category);
    return category;
  }

  var order = 0;
  setUp(() => order = 0);

  void add(
    Asset? asset,
    int minor, {
    Category? category,
    String? description,
    DateTime? date,
  }) {
    final tx = Transaction(
      amountMinor: minor,
      transactionDate: date ?? DateTime(2026, 8, 17, 23, 59),
      description: description,
      createdAt: createdAt.add(Duration(minutes: order++)),
    );
    // * Saldo aset hanya menghitung baris yang arahnya tersimpan
    tx.type = category?.type;
    tx.asset.target = asset;
    tx.category.target = category;
    store.storage.box<Transaction>().put(tx);
  }

  Future<String> export([
    Map<String, String> labels = const {},
    ExportParams params = const ExportParams(),
  ]) async {
    final result = await ExportRepositoryImpl(store.storage)
        .exportToExcel(
          params: params,
          exportDirectory: dir.path,
          labels: labels,
        )
        .run();
    return result.getOrElse((f) => throw Exception(f.message)).data!;
  }

  test('nominal berupa angka berformat sesuai mata uang tiap baris', () async {
    final expense = category('Makan', CategoryType.expense);
    add(asset('Rupiah', CurrencyCode.idr), 32000, category: expense);
    add(asset('Dolar', CurrencyCode.usd), 150, category: expense);
    add(asset('Yen', CurrencyCode.jpy), 400, category: expense);
    add(asset('Nol', CurrencyCode.usd), 0, category: expense);

    final sheet = readRawXlsx(await export())['Transactions']!;
    final rows = {
      for (var row = 2; row <= 5; row++)
        sheet['C$row'].value: (sheet['H$row'], sheet['K$row'].value),
    };
    void check(String name, String value, String format, String currency) {
      final (cell, code) = rows[name]!;
      expect(cell.isNumber, isTrue, reason: '$name: $cell');
      expect(num.parse(cell.value), num.parse(value), reason: '$name: $cell');
      expect(cell.format, format, reason: name);
      expect(code, currency);
    }

    check('Rupiah', '32000', '#,##0', 'IDR');
    check('Dolar', '1.5', '#,##0.00', 'USD');
    check('Yen', '400', '#,##0', 'JPY');
    check('Nol', '0', '#,##0.00', 'USD');
  });

  test('total per mata uang berupa angka dengan kolom mata uang', () async {
    final expense = category('Makan', CategoryType.expense);
    final income = category('Gaji', CategoryType.income);
    final usd = asset('Dolar', CurrencyCode.usd);
    final idr = asset('Rupiah', CurrencyCode.idr);
    add(usd, 10, category: expense);
    add(usd, 20, category: expense);
    add(idr, 5000, category: income);
    add(idr, 8000, category: expense);

    final book = readRawXlsx(await export());
    Map<String, (String, String, String)> summary(
      String name,
      String currencyColumn,
    ) {
      final sheet = book[name]!;
      return {
        for (final MapEntry(key: ref, value: cell) in sheet.cells.entries)
          if (ref.startsWith('A') && cell.value.startsWith('Total') ||
              ref.startsWith('A') && cell.value.startsWith('Net'))
            cell.value: (
              sheet['B${ref.substring(1)}'].isNumber
                  ? sheet['B${ref.substring(1)}'].value
                  : 'teks',
              sheet['B${ref.substring(1)}'].format,
              sheet['$currencyColumn${ref.substring(1)}'].value,
            ),
      };
    }

    // * 0.1 + 0.2 dijumlah sebagai integer: bukan 0.30000000000000004
    expect(summary('Transactions', 'K'), {
      'Total Income (IDR)': ('5000', '#,##0', 'IDR'),
      'Total Expense (IDR)': ('8000', '#,##0', 'IDR'),
      'Net (IDR)': ('-3000', '#,##0', 'IDR'),
      'Total Income (USD)': ('0.0', '#,##0.00', 'USD'),
      'Total Expense (USD)': ('0.3', '#,##0.00', 'USD'),
      'Net (USD)': ('-0.3', '#,##0.00', 'USD'),
    });
    expect(summary('Assets', 'F'), {
      'Total Balance (IDR)': ('-3000', '#,##0', 'IDR'),
      'Total Balance (USD)': ('-0.3', '#,##0.00', 'USD'),
    });
  });

  test('saldo negatif dan nominal sangat besar tetap angka utuh', () async {
    // * Batas server 10^15 satuan terkecil
    asset('Rupiah', CurrencyCode.idr, opening: maxAmountMinor);
    asset('Dolar', CurrencyCode.usd, opening: -(maxAmountMinor - 1));

    final path = await export();
    final sheet = readRawXlsx(path)['Assets']!;
    final rows = {
      for (var row = 2; row <= 3; row++) sheet['B$row'].value: sheet['D$row'],
    };

    expect(rows['Rupiah']!.value, '1000000000000000');
    expect(rows['Rupiah']!.format, '#,##0');
    expect(rows['Dolar']!.value, '-9999999999999.99');
    expect(rows['Dolar']!.format, '#,##0.00');
    // * Angka besar tidak boleh jadi ##### di kolom sempit
    expect(sheet.widths['D'], greaterThanOrEqualTo(22));
    expect(sheet.widths['B'], greaterThanOrEqualTo(22));

    final values = Excel.decodeBytes(
      File(path).readAsBytesSync(),
    ).tables['Assets']!.rows.skip(1).take(2).map((row) => row[3]!.value);
    expect(
      values,
      containsAll([
        const IntCellValue(maxAmountMinor),
        const DoubleCellValue(-9999999999999.99),
      ]),
    );
  });

  test('transaksi tanpa kategori atau tanpa aset ikut diekspor', () async {
    add(asset('Rupiah', CurrencyCode.idr), 500);
    add(null, 999);

    final sheet = readRawXlsx(await export())['Transactions']!;

    expect(sheet['E2'].value, '-');
    expect(sheet['H2'].toString(), 'n|500|#,##0');
    expect(sheet['C3'].value, '-');
    expect(sheet['H3'].toString(), 'n|999|#,##0');
    expect(sheet['K3'].value, 'IDR');
  });

  test(
    'transaksi tanpa aset tidak ikut kalau ekspor dibatasi per aset',
    () async {
      add(asset('Rupiah', CurrencyCode.idr), 500);
      final excluded = asset('Dolar', CurrencyCode.usd);
      add(null, 999);

      final sheet = readRawXlsx(
        await export(
          const {},
          ExportParams(excludedAssetUlids: [excluded.ulid]),
        ),
      )['Transactions']!;

      expect(sheet['H2'].value, '500');
      expect(sheet.cells.values.map((c) => c.value), isNot(contains('999')));
    },
  );
  for (final (tag, lcid, category_, amountHeader, total) in [
    ('en-US', '[\$-409]', 'Expense', 'Amount', 'Total Expense'),
    ('id-ID', '[\$-421]', 'Pengeluaran', 'Jumlah', 'Total Pengeluaran'),
  ]) {
    test('$tag: tanggal asli, label dan nama bulan ikut bahasa', () async {
      final date = DateTime(2026, 8, 17, 23, 59);
      add(
        asset('Kas', CurrencyCode.idr),
        1000,
        category: category('Makan', CategoryType.expense),
        date: date,
      );

      final labels = _labels(tag);
      final path = await export(labels);
      final book = readRawXlsx(path);
      final tx = book[labels['sheet.transactions']]!;

      expect(tx['H1'].value, amountHeader);
      expect(tx['F2'].value, category_);
      expect(tx['A5'].value, total);

      expect(tx['B2'].isNumber, isTrue);
      expect(
        double.parse(tx['B2'].value),
        _serial(DateTime(date.year, date.month, date.day)),
      );
      expect(tx['B2'].format, '${lcid}dd mmm yyyy');
      expect(double.parse(tx['J2'].value), closeTo(_serial(createdAt), 1e-6));
      expect(tx['J2'].format, '${lcid}dd mmm yyyy hh:mm');
      expect(tx.widths['B'], greaterThanOrEqualTo(12));
      expect(tx.widths['J'], greaterThanOrEqualTo(18));

      for (final (sheet, ref) in [('assets', 'E2'), ('categories', 'G2')]) {
        final cell = book[labels['sheet.$sheet']]![ref];
        expect(cell.format, '${lcid}dd mmm yyyy hh:mm', reason: sheet);
        expect(double.parse(cell.value), closeTo(_serial(createdAt), 1e-6));
        expect(book[labels['sheet.$sheet']]!.widths[ref[0]], greaterThan(17));
      }

      final decoded = Excel.decodeBytes(File(path).readAsBytesSync());
      expect(
        decoded.tables[labels['sheet.transactions']]!.rows[1][1]!.value,
        const DateCellValue(year: 2026, month: 8, day: 17),
      );
    });
  }

  test('teks berawalan = + - @ tetap teks, bukan rumus', () async {
    const risky = ['=HYPERLINK("http://x","y")', '+1+1', '-2+3', '@SUM(1)'];
    for (final text in risky) {
      add(
        asset(text, CurrencyCode.idr),
        1,
        category: category(text, CategoryType.expense),
        description: text,
      );
    }

    final book = readRawXlsx(await export());
    final tx = book['Transactions']!;

    for (final column in ['C', 'E', 'I']) {
      final cells = [for (var row = 2; row <= 5; row++) tx['$column$row']];
      expect(cells.map((c) => c.value), containsAll(risky), reason: column);
      expect(cells.every((c) => c.isText), isTrue, reason: column);
    }
    expect(
      book.values.expand((s) => s.cells.values).any((c) => c.hasFormula),
      isFalse,
    );
  });
}
