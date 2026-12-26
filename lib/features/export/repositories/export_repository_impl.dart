import 'package:easy_localization/easy_localization.dart'
    show StringTranslateExtension;
import 'package:ikuyo_finance/core/wrapper/user_exception.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'dart:io';

import 'package:excel_community/excel_community.dart';
import 'package:fpdart/fpdart.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_book.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/features/asset/services/asset_balance.dart';
import 'package:ikuyo_finance/core/storage/query_extensions.dart';
import 'package:ikuyo_finance/core/wrapper/failure.dart';
import 'package:ikuyo_finance/core/wrapper/success.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/export/models/export_params.dart';
import 'package:ikuyo_finance/features/export/repositories/export_repository.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction_effective_date.dart';
import 'package:ikuyo_finance/objectbox.g.dart';
import 'package:intl/intl.dart';

/// Sel angka atau tanggal beserta formatnya; `String` ditulis sebagai teks
typedef _Typed = (CellValue, NumFormat);

class ExportRepositoryImpl implements ExportRepository {
  // * Cukup untuk 10^15 (batas server) beserta pemisah dan tanda minus
  static const double _moneyWidth = 24;
  static const double _dateTimeWidth = 20;

  final ObjectBoxStorage _storage;

  const ExportRepositoryImpl(this._storage);

  Box<Asset> get _assetBox => _storage.box<Asset>();
  Box<Category> get _categoryBox => _storage.box<Category>();
  Box<Transaction> get _transactionBox => _storage.box<Transaction>();

  List<Asset> _liveAssets() =>
      _assetBox.query(Asset_.deletedAt.isNull()).findAndClose();

  List<Category> _liveCategories() =>
      _categoryBox.query(Category_.deletedAt.isNull()).findAndClose();

  @override
  TaskEither<Failure, Success<List<Asset>>> getAssetsForFilter() {
    return TaskEither.tryCatch(
      () async {
        final assets = _liveAssets();
        return Success(message: 'Assets loaded', data: assets);
      },
      (error, stackTrace) {
        logError('Gagal memuat aset untuk filter', error, stackTrace);
        return Failure(
          message: LocaleKeys.exportMessageAssetsFailed.tr(
            namedArgs: {'error': '$error'},
          ),
        );
      },
    );
  }

  @override
  TaskEither<Failure, Success<List<Category>>> getCategoriesForFilter() {
    return TaskEither.tryCatch(
      () async {
        final categories = _liveCategories();
        return Success(message: 'Categories loaded', data: categories);
      },
      (error, stackTrace) {
        logError('Gagal memuat kategori untuk filter', error, stackTrace);
        return Failure(
          message: LocaleKeys.exportMessageCategoriesFailed.tr(
            namedArgs: {'error': '$error'},
          ),
        );
      },
    );
  }

  @override
  TaskEither<Failure, Success<String>> exportToExcel({
    required ExportParams params,
    required String exportDirectory,
    required Map<String, String> labels,
  }) {
    return TaskEither.tryCatch(
      () async {
        logService('Export Excel', 'Memulai proses ekspor');

        // * Query data
        final book = CurrencyBook.read(_storage.store);
        final allAssets = _liveAssets();
        fillBalances(_storage.store, allAssets);
        final allCategories = _liveCategories();
        final allTransactions = _transactionBox
            .query(Transaction_.deletedAt.isNull())
            .findAndClose();

        // * Terapkan filter exclusion
        final assets = allAssets
            .where((a) => !params.excludedAssetUlids.contains(a.ulid))
            .toList();

        final categories = allCategories
            .where((c) => !params.excludedCategoryUlids.contains(c.ulid))
            .toList();

        // * Kumpulkan ULID asset dan category yang lolos filter
        final includedAssetUlids = assets.map((a) => a.ulid).toSet();
        final includedCategoryUlids = categories.map((c) => c.ulid).toSet();

        // * Filter transaksi: sesuai date range + asset/category yang dipilih
        var transactions = allTransactions.where((t) {
          final asset = t.asset.target;
          // * Tanpa aset ikut diekspor, kecuali ekspor dibatasi per aset
          if (asset == null) return params.excludedAssetUlids.isEmpty;
          return includedAssetUlids.contains(asset.ulid);
        }).toList();

        if (params.startDate != null) {
          final start = DateTime(
            params.startDate!.year,
            params.startDate!.month,
            params.startDate!.day,
          );
          transactions = transactions
              .where((t) => !t.effectiveDate.isBefore(start))
              .toList();
        }

        if (params.endDate != null) {
          final end = DateTime(
            params.endDate!.year,
            params.endDate!.month,
            params.endDate!.day,
            23,
            59,
            59,
            999,
          );
          transactions = transactions
              .where((t) => !t.effectiveDate.isAfter(end))
              .toList();
        }

        // * Filter transaksi: category yang dikecualikan tetap tampil sebagai '-'
        // * kecuali jika kita ingin exclude transaksinya juga — sesuai spec: category difilter
        transactions = transactions.where((t) {
          final cat = t.category.target;
          if (cat == null) return true; // transaksi tanpa category tetap masuk
          return includedCategoryUlids.contains(cat.ulid);
        }).toList();

        logInfo(
          'Data siap: ${transactions.length} transaksi, '
          '${assets.length} aset, ${categories.length} kategori',
        );

        // * Buat workbook
        final excel = Excel.createExcel();

        // * Hapus default sheet
        excel.delete('Sheet1');

        _buildTransactionSheet(excel, transactions, labels, book);
        _buildAssetSheet(excel, assets, labels, book);
        _buildCategorySheet(excel, categories, labels);

        // * Simpan file
        final dir = Directory(exportDirectory);
        if (!await dir.exists()) await dir.create(recursive: true);

        final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
        final filePath = '$exportDirectory/ikuyo_export_$timestamp.xlsx';

        final bytes = excel.save();
        if (bytes == null) {
          throw UserException(LocaleKeys.exportMessageEncodeFailed.tr());
        }

        await File(filePath).writeAsBytes(bytes);
        logInfo('File Excel disimpan: $filePath');

        return Success(
          message: LocaleKeys.exportMessageDone.tr(),
          data: filePath,
        );
      },
      (error, stackTrace) {
        logError('Gagal mengekspor ke Excel', error, stackTrace);
        return Failure(
          message: LocaleKeys.exportMessageFailed.tr(
            namedArgs: {'error': '$error'},
          ),
        );
      },
    );
  }

  // ── Sheet 1: Transactions ────────────────────────────────────────────────

  void _buildTransactionSheet(
    Excel excel,
    List<Transaction> transactions,
    Map<String, String> labels,
    CurrencyBook book,
  ) {
    final sheetName = labels['sheet.transactions'] ?? 'Transactions';
    final sheet = excel[sheetName];

    // * Header row
    final headers = [
      labels['col.no'] ?? 'No',
      labels['col.date'] ?? 'Date',
      labels['col.asset'] ?? 'Asset',
      labels['col.assetType'] ?? 'Asset Type',
      labels['col.category'] ?? 'Category',
      labels['col.categoryType'] ?? 'Category Type',
      labels['col.parentCategory'] ?? 'Parent Category',
      labels['col.amount'] ?? 'Amount',
      labels['col.description'] ?? 'Description',
      labels['col.createdAt'] ?? 'Created At',
      labels['col.currency'] ?? 'Currency',
    ];

    _writeHeaderRow(sheet, headers);

    final dateFormat = _dateFormat(labels, 'dd mmm yyyy');
    final dateTimeFormat = _dateFormat(labels, 'dd mmm yyyy hh:mm');

    // * Mata uang berbeda tidak pernah dijumlahkan
    final income = <CurrencyCode, int>{};
    final expense = <CurrencyCode, int>{};

    // * Data rows
    for (var i = 0; i < transactions.length; i++) {
      final t = transactions[i];
      final asset = t.asset.target;
      final category = t.category.target;
      final assetTypeName = asset != null
          ? _assetTypeLabel(asset.assetType, labels)
          : '-';
      final categoryTypeName = _categoryTypeLabel(t.direction, labels);

      // * Arah sama dengan perhitungan saldo aset
      final currency = book.ofTransaction(t);
      final totals = t.direction == CategoryType.income ? income : expense;
      totals[currency] = (totals[currency] ?? 0) + t.amountMinor!;

      final row = [
        (i + 1).toString(),
        t.transactionDate != null
            ? (DateCellValue.fromDateTime(t.transactionDate!), dateFormat)
            : '-',
        asset?.name ?? '-',
        assetTypeName,
        category?.name ?? '-',
        categoryTypeName,
        category?.parent.target?.name ?? '-',
        _money(currency, t.amountMinor!),
        t.description ?? '-',
        (DateTimeCellValue.fromDateTime(t.createdAt), dateTimeFormat),
        currency.name.toUpperCase(),
      ];

      _writeDataRow(sheet, i + 1, row);
    }

    // * Summary rows (kosong satu baris dulu), satu blok per mata uang
    var row = transactions.length + 2;
    final currencies = _ordered({...income.keys, ...expense.keys}, book.main);
    for (final currency in currencies) {
      final suffix = currencies.length == 1
          ? ''
          : ' (${currency.name.toUpperCase()})';
      final totalIncome = income[currency] ?? 0;
      final totalExpense = expense[currency] ?? 0;
      for (final (label, minor) in [
        (labels['summary.totalIncome'] ?? 'Total Income', totalIncome),
        (labels['summary.totalExpense'] ?? 'Total Expense', totalExpense),
        (labels['summary.net'] ?? 'Net', totalIncome - totalExpense),
      ]) {
        _writeSummaryRow(
          sheet,
          row++,
          '$label$suffix',
          currency,
          minor,
          currencyColumn: headers.length - 1,
        );
      }
    }

    // * Angka yang tidak muat tampil sebagai ####; kolom 1 juga berisi total
    _setWidths(sheet, {1: _moneyWidth, 7: _moneyWidth, 9: _dateTimeWidth});
  }

  // ── Sheet 2: Assets ──────────────────────────────────────────────────────

  void _buildAssetSheet(
    Excel excel,
    List<Asset> assets,
    Map<String, String> labels,
    CurrencyBook book,
  ) {
    final sheetName = labels['sheet.assets'] ?? 'Assets';
    final sheet = excel[sheetName];

    final headers = [
      labels['col.no'] ?? 'No',
      labels['col.name'] ?? 'Name',
      labels['col.type'] ?? 'Type',
      labels['col.balance'] ?? 'Balance',
      labels['col.createdAt'] ?? 'Created At',
      labels['col.currency'] ?? 'Currency',
    ];

    _writeHeaderRow(sheet, headers);

    final dateTimeFormat = _dateFormat(labels, 'dd mmm yyyy hh:mm');
    final balances = <CurrencyCode, int>{};

    for (var i = 0; i < assets.length; i++) {
      final a = assets[i];
      final currency = book.of(a);
      balances[currency] = (balances[currency] ?? 0) + a.balanceMinor!;

      final row = [
        (i + 1).toString(),
        a.name,
        _assetTypeLabel(a.assetType, labels),
        _money(currency, a.balanceMinor!),
        (DateTimeCellValue.fromDateTime(a.createdAt), dateTimeFormat),
        currency.name.toUpperCase(),
      ];

      _writeDataRow(sheet, i + 1, row);
    }

    var row = assets.length + 2;
    final currencies = _ordered(balances.keys.toSet(), book.main);
    for (final currency in currencies) {
      final suffix = currencies.length == 1
          ? ''
          : ' (${currency.name.toUpperCase()})';
      _writeSummaryRow(
        sheet,
        row++,
        '${labels['summary.totalBalance'] ?? 'Total Balance'}$suffix',
        currency,
        balances[currency]!,
        currencyColumn: headers.length - 1,
      );
    }

    _setWidths(sheet, {1: _moneyWidth, 3: _moneyWidth, 4: _dateTimeWidth});
  }

  // ── Sheet 3: Categories ──────────────────────────────────────────────────

  void _buildCategorySheet(
    Excel excel,
    List<Category> categories,
    Map<String, String> labels,
  ) {
    final sheetName = labels['sheet.categories'] ?? 'Categories';
    final sheet = excel[sheetName];

    final headers = [
      labels['col.no'] ?? 'No',
      labels['col.name'] ?? 'Name',
      labels['col.type'] ?? 'Type',
      labels['col.parentCategory'] ?? 'Parent Category',
      labels['col.icon'] ?? 'Icon',
      labels['col.color'] ?? 'Color',
      labels['col.createdAt'] ?? 'Created At',
    ];

    _writeHeaderRow(sheet, headers);

    final dateTimeFormat = _dateFormat(labels, 'dd mmm yyyy hh:mm');

    for (var i = 0; i < categories.length; i++) {
      final c = categories[i];

      final row = [
        (i + 1).toString(),
        c.name,
        _categoryTypeLabel(c.categoryType, labels),
        c.parent.target?.name ?? '-',
        c.icon ?? '-',
        c.color ?? '-',
        (DateTimeCellValue.fromDateTime(c.createdAt), dateTimeFormat),
      ];

      _writeDataRow(sheet, i + 1, row);
    }

    _setWidths(sheet, {6: _dateTimeWidth});
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  void _writeHeaderRow(Sheet sheet, List<String> headers) {
    for (var col = 0; col < headers.length; col++) {
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 0),
      );
      cell.value = TextCellValue(headers[col]);
      cell.cellStyle = CellStyle(
        bold: true,
        backgroundColorHex: ExcelColor.fromHexString('#4A90D9'),
        fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
      );
    }
  }

  void _writeDataRow(Sheet sheet, int rowIndex, List<Object> values) {
    for (var col = 0; col < values.length; col++) {
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: col, rowIndex: rowIndex),
      );
      switch (values[col]) {
        case (final CellValue value, final NumFormat format):
          cell.value = value;
          cell.cellStyle = CellStyle(numberFormat: format);
        case final text:
          // * Selalu teks, juga kalau diawali = + - @
          cell.value = TextCellValue('$text');
      }
    }
  }

  void _writeSummaryRow(
    Sheet sheet,
    int rowIndex,
    String label,
    CurrencyCode currency,
    int minor, {
    required int currencyColumn,
  }) {
    final (value, format) = _money(currency, minor);
    for (final (col, cellValue, numberFormat) in [
      (0, TextCellValue(label), NumFormat.standard_0),
      (1, value, format),
      (
        currencyColumn,
        TextCellValue(currency.name.toUpperCase()),
        NumFormat.standard_0,
      ),
    ]) {
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: col, rowIndex: rowIndex),
      );
      cell.value = cellValue;
      cell.cellStyle = CellStyle(
        bold: true,
        italic: true,
        numberFormat: numberFormat,
      );
    }
  }

  void _setWidths(Sheet sheet, Map<int, double> widths) =>
      widths.forEach(sheet.setColumnWidth);

  String _assetTypeLabel(AssetType type, Map<String, String> labels) {
    return switch (type) {
      AssetType.cash => labels['assetType.cash'] ?? 'Cash',
      AssetType.bank => labels['assetType.bank'] ?? 'Bank',
      AssetType.eWallet => labels['assetType.eWallet'] ?? 'E-Wallet',
      AssetType.stock => labels['assetType.stock'] ?? 'Stock',
      AssetType.crypto => labels['assetType.crypto'] ?? 'Crypto',
    };
  }

  String _categoryTypeLabel(CategoryType type, Map<String, String> labels) {
    return switch (type) {
      CategoryType.income => labels['categoryType.income'] ?? 'Income',
      CategoryType.expense => labels['categoryType.expense'] ?? 'Expense',
    };
  }

  List<CurrencyCode> _ordered(Set<CurrencyCode> found, CurrencyCode main) => [
    if (found.contains(main)) main,
    ...CurrencyCode.values.where((c) => c != main && found.contains(c)),
  ];

  // * Angka asli supaya bisa dihitung; mata uangnya ada di kolom tersendiri
  _Typed _money(CurrencyCode code, int minor) {
    final digits = CurrencyBook.digits(code);
    return digits == 0
        ? (IntCellValue(minor), NumFormat.standard_3)
        : (DoubleCellValue(minorToAmount(minor, digits)), NumFormat.standard_4);
  }

  // * Tanpa kode bahasa, nama bulan mengikuti perangkat yang membuka file
  NumFormat _dateFormat(Map<String, String> labels, String pattern) {
    final lcid = labels['locale'] == 'id' ? '421' : '409';
    return NumFormat.custom(formatCode: '[\$-$lcid]$pattern');
  }
}
