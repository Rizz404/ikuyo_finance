// Regresi: tab Bulanan menjumlahkan daftar harian yang berhalaman (20 baris)
// dan dibatasi bulan, dan crash kalau semua pengeluaran sebulan nol.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/bloc/transaction_bloc.dart';
import 'package:ikuyo_finance/features/transaction/models/create_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/models/update_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/widgets/calendar_transaction_view.dart';
import 'package:ikuyo_finance/features/transaction/widgets/monthly_transaction_view.dart';
import 'package:ikuyo_finance/features/transaction/widgets/transaction_totals.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime.now();
  final otherMonth = now.month == 1 ? 2 : now.month - 1;
  late TestApp app;
  late Asset cash, bank;
  late Category food;

  void seed(
    int count, {
    int? year,
    int? month,
    int minor = 1000,
    Asset? asset,
  }) => app.storage.box<Transaction>().putMany([
    for (var i = 0; i < count; i++)
      Transaction(
          amountMinor: minor,
          type: CategoryType.expense.index,
          transactionDate: DateTime(
            year ?? now.year,
            month ?? now.month,
            1 + i % 28,
            10,
          ),
        )
        ..asset.target = asset ?? cash
        ..category.target = food,
  ]);

  Future<void> boot(WidgetTester tester) async {
    app = (await tester.runAsync(() {
      SharedPreferences.setMockInitialValues({
        StorageKeys.currency: 'idr',
        'cached_exchange_rates': '{"usd":1.0,"idr":16000.0}',
        'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
      });
      rootBundle.clear();
      return TestApp.boot();
    }))!;
    addTearDown(app.close);
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    cash = Asset(name: 'Cash', type: 0, currency: 'idr');
    bank = Asset(name: 'Bank', type: 1, currency: 'idr');
    app.storage.box<Asset>().putMany([cash, bank]);
    food = Category(name: 'Food', type: CategoryType.expense.index);
    app.storage.box<Category>().put(food);
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(app.build());
    await tester.pumpAndSettle();
  }

  Future<void> tab(WidgetTester tester, String name) async {
    await tester.tap(find.text(name).first);
    await tester.pumpAndSettle();
  }

  TransactionBloc blocOf(WidgetTester tester) =>
      tester.element(find.byType(TabBarView).first).read<TransactionBloc>();

  /// Yang diterima tampilan, per bulan
  Map<int, int> shown(WidgetTester tester) {
    final view = tester.widget<MonthlyTransactionView>(
      find.byType(MonthlyTransactionView),
    );
    final sums = <int, int>{};
    for (final t in view.transactions) {
      final month = t.transactionDate!.month;
      sums[month] = (sums[month] ?? 0) + t.amountMinor!;
    }
    return sums;
  }

  testWidgets('pertama dibuka: semua bulan lengkap', (tester) async {
    await boot(tester);
    seed(25);
    seed(30, month: otherMonth);
    seed(3, year: now.year - 1);
    await open(tester);
    await tab(tester, 'Monthly');

    expect(shown(tester), {now.month: 25000, otherMonth: 30000});
    expect(find.text('Rp 25.000'), findsWidgets);
    expect(find.text('Rp 30.000'), findsWidgets);
  });

  testWidgets('tetap lengkap setelah segarkan dan pindah tab', (tester) async {
    await boot(tester);
    seed(25);
    seed(30, month: otherMonth);
    seed(41, year: now.year - 1);
    await open(tester);
    final full = {now.month: 25000, otherMonth: 30000};
    await tab(tester, 'Monthly');

    final pull = tester
        .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
        .show();
    await tester.pumpAndSettle();
    await pull;
    expect(shown(tester), full, reason: 'tarik untuk menyegarkan');

    // * Dipakai saat kurs atau mata uang utama berubah
    blocOf(tester).add(const TransactionRefreshed());
    await tester.pumpAndSettle();
    expect(shown(tester), full, reason: 'disegarkan');

    await tester.tap(find.byIcon(Icons.chevron_left).first);
    await tester.pumpAndSettle();
    expect(shown(tester), {now.month: 41000}, reason: 'tahun lalu');
    blocOf(tester).add(const TransactionRefreshed());
    await tester.pumpAndSettle();
    expect(shown(tester), {now.month: 41000}, reason: 'tahun lalu, segar');

    await tab(tester, 'Daily');
    await tab(tester, 'Monthly');
    expect(shown(tester), {now.month: 41000}, reason: 'kembali ke tab');
  });

  testWidgets('mengikuti transaksi yang dibuat, diubah, dan dihapus', (
    tester,
  ) async {
    await boot(tester);
    seed(25);
    seed(30, month: otherMonth);
    await open(tester);
    await tab(tester, 'Monthly');
    final bloc = blocOf(tester);

    bloc.add(
      TransactionCreated(
        params: CreateTransactionParams(
          assetUlid: cash.ulid,
          categoryUlid: food.ulid,
          amount: 500,
          transactionDate: DateTime(now.year, otherMonth, 5),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(shown(tester), {now.month: 25000, otherMonth: 30500});

    final row = app.storage.box<Transaction>().getAll().firstWhere(
      (t) => t.transactionDate!.month == otherMonth,
    );
    bloc.add(
      TransactionUpdated(
        params: UpdateTransactionParams(ulid: row.ulid, amount: 1500),
      ),
    );
    await tester.pumpAndSettle();
    expect(shown(tester), {now.month: 25000, otherMonth: 31000});

    bloc.add(TransactionDeleted(ulid: row.ulid));
    await tester.pumpAndSettle();
    expect(shown(tester), {now.month: 25000, otherMonth: 29500});
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('filter aset dan nominal tetap berlaku', (tester) async {
    await boot(tester);
    seed(25);
    seed(22, month: otherMonth, asset: bank);
    seed(21, month: otherMonth, asset: bank, minor: 7000);
    await open(tester);
    final bloc = blocOf(tester);
    bloc.add(
      TransactionFiltered(
        assetUlid: bank.ulid,
        minAmount: 5000,
        startDate: DateTime(now.year, now.month),
        endDate: DateTime(now.year, now.month + 1, 0, 23, 59),
      ),
    );
    await tester.pumpAndSettle();
    await tab(tester, 'Monthly');

    expect(shown(tester), {otherMonth: 147000});
  });

  testWidgets('tab Harian menyimpan bulan, filter, dan halamannya', (
    tester,
  ) async {
    await boot(tester);
    seed(45);
    seed(30, month: otherMonth);
    await open(tester);
    final bloc = blocOf(tester);
    bloc.add(const TransactionFetchedMore());
    await tester.pumpAndSettle();
    final before = bloc.state;
    expect(before.transactions, hasLength(40));

    await tab(tester, 'Monthly');
    await tester.tap(find.byIcon(Icons.chevron_left).first);
    await tester.pumpAndSettle();
    await tab(tester, 'Daily');

    final after = bloc.state;
    expect(
      after.transactions.map((t) => t.ulid),
      before.transactions.map((t) => t.ulid),
    );
    expect(
      (
        after.currentMonth,
        after.currentStartDateFilter,
        after.currentEndDateFilter,
        after.nextCursor,
        after.hasReachedMax,
      ),
      (
        before.currentMonth,
        before.currentStartDateFilter,
        before.currentEndDateFilter,
        before.nextCursor,
        before.hasReachedMax,
      ),
    );
  });

  for (final deleted in [false, true]) {
    testWidgets('kalender lengkap setelah transaksi '
        '${deleted ? 'dihapus' : 'dibuat'} di halaman pertama', (tester) async {
      await boot(tester);
      seed(45);
      await open(tester);
      final bloc = blocOf(tester);
      expect(bloc.state.transactions, hasLength(20));
      bloc.add(
        deleted
            ? TransactionDeleted(ulid: bloc.state.transactions.first.ulid)
            : TransactionCreated(
                params: CreateTransactionParams(
                  assetUlid: cash.ulid,
                  categoryUlid: food.ulid,
                  amount: 1000,
                  transactionDate: DateTime(now.year, now.month, 28, 12),
                ),
              ),
      );
      await tester.pumpAndSettle();
      await tab(tester, 'Calendar');

      final rows = bloc.state.transactions;
      expect(rows.map((t) => t.ulid).toSet(), hasLength(deleted ? 44 : 46));
      final total = tester
          .element(find.byType(CalendarTransactionView))
          .totalOfTransactions(rows);
      expect(total.amount, deleted ? 44000 : 46000);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    });
  }

  testWidgets('semua pengeluaran nol tidak membuat layar gagal', (
    tester,
  ) async {
    await boot(tester);
    seed(1, minor: 0);
    await open(tester);
    await tab(tester, 'Monthly');
    expect(tester.takeException(), isNull);
    expect(find.text('Food'), findsWidgets);
    expect(find.textContaining('%'), findsNothing);

    app.router.go('/statistic');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final icon in [Icons.bar_chart, Icons.show_chart, Icons.pie_chart]) {
      final chip = find.descendant(
        of: find.byType(ChoiceChip),
        matching: find.byIcon(icon),
      );
      expect(chip, findsOneWidget);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$icon');
    }
  });
}
