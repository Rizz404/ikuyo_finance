// Data satu mata uang: semua angka sama persis dengan sebelum bagian 8.
// Berkas di `test/fixtures/currency_baseline` direkam dengan kode sebelum
// bagian 8 (commit 91f4c5a). Rekam ulang hanya kalau angkanya memang harus
// berubah: `IKUYO_RECORD_BASELINE=1 flutter test <berkas ini>`.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:excel_community/excel_community.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/asset/models/get_assets_params.dart';
import 'package:ikuyo_finance/features/budget/models/get_budgets_params.dart';
import 'package:ikuyo_finance/features/export/models/export_params.dart';
import 'package:ikuyo_finance/features/export/repositories/export_repository_impl.dart';
import 'package:ikuyo_finance/features/statistic/models/category_summary.dart';
import 'package:ikuyo_finance/features/statistic/models/get_statistic_params.dart';
import 'package:ikuyo_finance/features/transaction/models/get_transactions_params.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/migration_fixtures.dart';
import '../../support/migration_harness.dart';
import '../../support/test_app.dart';
import '../../support/test_logger.dart';

final _record = Platform.environment['IKUYO_RECORD_BASELINE'] == '1';
final _money = RegExp(r'(Rp|\$) -?\d');
final _screenDate = RegExp(r'[A-Z][a-z]{2} \d{1,2}, \d{4} · ');

/// Daftar panjang diringkas supaya berkasnya tetap kecil
Object _compact(List<Object?> rows) => rows.length <= 60
    ? rows
    : {
        'count': rows.length,
        'sha256': sha256.convert(utf8.encode(jsonEncode(rows))).toString(),
      };

Object _categories(List<CategorySummary> summaries) => [
  for (final s in [
    ...summaries,
  ]..sort((a, b) => (a.category?.ulid ?? '').compareTo(b.category?.ulid ?? '')))
    [s.category?.ulid, s.totalAmount, s.transactionCount, s.percentage],
];

/// Angka dari repository, tanpa tanggal yang bergantung pada zona waktu
Future<Map<String, Object>> _numbers(TestApp app, String exportDir) async {
  T get<T>(dynamic either) =>
      either.getOrElse((f) => throw Exception(f.message)).data as T;

  final result = <String, Object>{};

  for (final (name, params) in [
    ('assetsByBalanceAsc', (AssetSortOrder.ascending, null, null)),
    ('assetsByBalanceDesc', (AssetSortOrder.descending, null, null)),
    ('assetsFiltered', (AssetSortOrder.ascending, 1.0, 5000000.0)),
  ]) {
    final rows = get<List<dynamic>>(
      await app.assetRepository
          .getAssets(
            GetAssetsParams(
              limit: 100000,
              sortBy: AssetSortBy.balance,
              sortOrder: params.$1,
              minBalance: params.$2,
              maxBalance: params.$3,
            ),
          )
          .run(),
    );
    result[name] = _compact([
      for (final a in rows) [a.ulid, a.balanceMinor],
    ]);
  }

  for (final (name, order, min, max) in [
    ('txByAmountAsc', SortOrder.ascending, null, null),
    ('txByAmountDesc', SortOrder.descending, null, null),
    ('txFiltered', SortOrder.descending, 10.0, 50000.0),
  ]) {
    final rows = get<List<dynamic>>(
      await app.transactionRepository
          .getTransactions(
            GetTransactionsParams(
              limit: 1000000,
              sortBy: TransactionSortBy.amount,
              sortOrder: order,
              minAmount: min,
              maxAmount: max,
            ),
          )
          .run(),
    );
    result[name] = _compact([
      for (final t in rows) [t.ulid, t.amountMinor],
    ]);
  }

  for (final (name, start, end) in [
    ('statisticAll', DateTime(2000), DateTime(2100)),
    for (var month = 9; month <= 12; month++)
      (
        'statistic2026_$month',
        DateTime(2026, month),
        DateTime(2026, month + 1, 0, 23, 59, 59),
      ),
  ]) {
    final dynamic summary = get(
      await app.transactionRepository
          .getStatisticSummary(
            GetStatisticParams(startDate: start, endDate: end),
          )
          .run(),
    );
    result[name] = {
      'income': summary.totalIncome,
      'expense': summary.totalExpense,
      'incomeCategories': _categories(summary.incomeSummaries),
      'expenseCategories': _categories(summary.expenseSummaries),
    };
  }

  for (final (name, order, min) in [
    ('budgetsByLimitAsc', BudgetSortOrder.ascending, null),
    ('budgetsByLimitDesc', BudgetSortOrder.descending, null),
    ('budgetsFiltered', BudgetSortOrder.ascending, 100.0),
  ]) {
    final budgets = get<List<dynamic>>(
      await app.budgetRepository
          .getBudgets(
            GetBudgetsParams(
              limit: 1000,
              sortBy: BudgetSortBy.amountLimit,
              sortOrder: order,
              minAmountLimit: min,
            ),
          )
          .run(),
    );
    final rows = <Object>[];
    for (final b in budgets) {
      final dynamic p = get(
        await app.budgetRepository
            .getBudgetProgress(ulid: b.ulid, now: DateTime(2026, 12, 25, 12))
            .run(),
      );
      rows.add([b.ulid, b.amountLimitMinor, p.spentMinor, p.limitMinor]);
    }
    result[name] = _compact(rows);
  }

  final path = get<String>(
    await ExportRepositoryImpl(app.storage)
        .exportToExcel(
          // * Rekaman lama tanpa transaksi yang tidak punya aset; ekspor yang
          // * dibatasi per aset masih begitu
          params: const ExportParams(excludedAssetUlids: ['-']),
          exportDirectory: exportDir,
          labels: const {},
        )
        .run(),
  );
  final book = Excel.decodeBytes(File(path).readAsBytesSync());
  // * Hanya sel berisi nominal; kolom tanggal bergantung pada zona waktu.
  // * Sel nominal (angka) ditulis ulang seperti teks lama, jadi fixture sebelum
  // * bagian 8 tetap membuktikan angkanya tidak berubah
  for (final (sheet, amountColumn, currencyColumn) in [
    ('Transactions', 7, 10),
    ('Assets', 3, 5),
  ]) {
    final cells = <String>[];
    for (final row in book.tables[sheet]!.rows.skip(1)) {
      if (row.isEmpty || row[0]?.value == null) continue;
      final summary = int.tryParse('${row[0]!.value}') == null;
      final money = summary ? 1 : amountColumn;
      for (var col = 0; col < row.length; col++) {
        final value = row[col]?.value;
        if (col == money) {
          final code = CurrencyCode.values.byName(
            '${row[currencyColumn]!.value}'.toLowerCase(),
          );
          final number = switch (value) {
            IntCellValue(:final value) => value,
            DoubleCellValue(:final value) => value,
            _ => throw StateError('$sheet: nominal bukan angka: $value'),
          };
          cells.add(
            '${Currency.getByCode(code).symbol} '
            '${NumberFormat('#,##0.##').format(number)}',
          );
        } else if (value != null && _money.hasMatch('$value')) {
          cells.add('$value');
        }
      }
    }
    cells.sort();
    result['export$sheet'] = _compact(cells);
  }
  return result;
}

List<String> _moneyOnScreen(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text)))
    if (text.data != null && _money.hasMatch(text.data!)) text.data!,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(bootstrapTestLogger);

  for (final fixture in migrationFixtures()) {
    testWidgets(
      '${fixture.name}: angka sama dengan sebelum bagian 8',
      (tester) async {
        final currency = currencyOf(fixture);
        SharedPreferences.setMockInitialValues({
          StorageKeys.currency: currency.name,
          'cached_exchange_rates': '{"usd":1.0,"idr":16800.0}',
          'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
        });
        rootBundle.clear();
        tester.view.physicalSize = const Size(1200, 6000);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);

        late Install install;
        late TestApp app;
        late Map<String, Object> snapshot;
        await tester.runAsync(() async {
          install = Install.fromFixture(fixture);
          await install.migrate(preference: currency.name, currency: currency);
          app = await TestApp.boot(directory: install.database);
          snapshot = await _numbers(app, '${install.root.path}/export');
        });
        addTearDown(() {
          app.close();
          install.delete();
        });

        await tester.pumpWidget(app.build());
        await tester.pumpAndSettle();
        // * Hanya layar yang tidak bergantung pada tanggal hari ini
        app.router.go('/asset');
        await tester.pumpAndSettle();
        snapshot['screenAssetList'] = _moneyOnScreen(tester);
        await tester.tap(
          find.descendant(
            of: find.byType(TabBar),
            matching: find.text('Statistic'),
          ),
        );
        await tester.pumpAndSettle();
        snapshot['screenAssetStatistic'] = _moneyOnScreen(tester);
        for (final (name, route) in [
          ('screenDataCheck', '/data-check'),
          ('screenOrphans', '/orphan-transactions'),
        ]) {
          app.router.go(route);
          await tester.pumpAndSettle();
          snapshot[name] = _moneyOnScreen(tester);
        }
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();

        final file = File(
          'test/fixtures/currency_baseline/'
          '${fixture.name.replaceAll('/', '_')}.json',
        );
        final actual = const JsonEncoder.withIndent(' ').convert(snapshot);
        if (_record) {
          file.parent.createSync(recursive: true);
          file.writeAsStringSync('$actual\n');
        }
        // * Tanggal di layar bergantung pada zona waktu; yang dibandingkan angkanya
        Object? withoutDates(String json) =>
            jsonDecode(json.replaceAll(_screenDate, ''));
        expect(
          withoutDates(actual),
          withoutDates(file.readAsStringSync()),
          reason: fixture.name,
        );
      },
      timeout: const Timeout(Duration(minutes: 5)),
    );
  }
}
