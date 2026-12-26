// Regresi: filter nominal salah 10 atau 100 kali, tetap memakai angka lama
// setelah mata uang utama berganti, dan kehilangan baris tepat di batasnya.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/storage/data_version.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/asset/bloc/asset_bloc.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/budget/bloc/budget_bloc.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/bloc/transaction_bloc.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/shared/widgets/app_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mixed_currencies.dart';
import '../support/objectbox_test_store.dart';
import '../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('layar', () {
    late TestApp app;

    Future<void> boot(
      WidgetTester tester, {
      CurrencyCode main = CurrencyCode.idr,
      bool online = true,
      DateTime? ratesAt,
    }) async {
      app = (await tester.runAsync(() {
        SharedPreferences.setMockInitialValues({
          StorageKeys.currency: main.name,
          if (online) ...{
            'cached_exchange_rates': '{"usd":1.0,"idr":16000.0,"jpy":160.0}',
            'exchange_rates_timestamp':
                (ratesAt ?? DateTime.now()).millisecondsSinceEpoch,
          },
        });
        rootBundle.clear();
        return TestApp.boot();
      }))!;
      addTearDown(app.close);
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      MixedData(app.storage, main: main);
    }

    Future<void> open(
      WidgetTester tester,
      String location, {
      Future<void> Function()? resumeRun,
    }) async {
      await tester.pumpWidget(app.build(resumeRun: resumeRun));
      await tester.pumpAndSettle();
      app.router.go(location);
      await tester.pumpAndSettle();
    }

    Finder field(String name) => find.byWidgetPredicate(
      (w) => w is FormBuilderTextField && w.name == name,
    );

    String? value(WidgetTester tester, String name) =>
        tester
                .state<FormBuilderState>(find.byType(FormBuilder).last)
                .fields[name]
                ?.value
            as String?;

    BuildContext ctx(WidgetTester tester) =>
        tester.element(find.byType(Scaffold).last);

    Future<void> openSheet(WidgetTester tester) async {
      await tester.tap(find.widgetWithIcon(IconButton, Icons.filter_list).last);
      await tester.pumpAndSettle();
    }

    Future<void> apply(WidgetTester tester) async {
      await tester.tap(find.byType(AppButton).last);
      await tester.pumpAndSettle();
    }

    final sheets =
        <(String, String, (double?, double?) Function(BuildContext))>[
          (
            '/',
            'amount',
            (c) {
              final s = c.read<TransactionBloc>().state;
              return (s.currentMinAmount, s.currentMaxAmount);
            },
          ),
          (
            '/asset',
            'balance',
            (c) {
              final s = c.read<AssetBloc>().state;
              return (s.currentMinBalance, s.currentMaxBalance);
            },
          ),
          (
            '/budget',
            'amount_limit',
            (c) {
              final s = c.read<BudgetBloc>().state;
              return (s.currentMinAmountLimit, s.currentMaxAmountLimit);
            },
          ),
        ];

    for (final (route, name, bounds) in sheets) {
      testWidgets('$route: utama USD, 12.50 tetap 12,50', (tester) async {
        await boot(tester, main: CurrencyCode.usd);
        await open(tester, route);
        await openSheet(tester);
        await tester.enterText(field('min_$name'), '12.50');
        await tester.enterText(field('max_$name'), '1300');
        await apply(tester);
        expect(bounds(ctx(tester)), (12.5, 1300));
        // * Penanda filter aktif hanya ada di layar transaksi
        expect(
          find.text(r'$ 12.50 - $ 1,300.00'),
          route == '/' ? findsOneWidget : findsNothing,
        );

        await openSheet(tester);
        expect(value(tester, 'min_$name'), '12.50');
        expect(value(tester, 'max_$name'), '1,300.00');
        await apply(tester);
        expect(bounds(ctx(tester)), (12.5, 1300));
      });

      testWidgets('$route: utama IDR, dibuka lagi lalu diubah', (tester) async {
        await boot(tester);
        await open(tester, route);
        await openSheet(tester);
        await tester.enterText(field('min_$name'), '25000');
        await apply(tester);
        expect(bounds(ctx(tester)), (25000, null));

        await openSheet(tester);
        expect(value(tester, 'min_$name'), '25.000');
        await tester.enterText(field('min_$name'), '35.000');
        await apply(tester);
        expect(bounds(ctx(tester)), (35000, null));

        await openSheet(tester);
        await tester.enterText(field('min_$name'), '');
        await apply(tester);
        expect(bounds(ctx(tester)), (null, null));
      });
    }

    testWidgets('mata uang utama diganti: hanya batas nominal yang dibuang', (
      tester,
    ) async {
      await boot(tester);
      await open(tester, '/');
      final c = ctx(tester);
      final transactions = c.read<TransactionBloc>();
      final assets = c.read<AssetBloc>();
      final budgets = c.read<BudgetBloc>();
      final food = app.storage.box<Category>().getAll().first;
      final from = DateTime(2026, 12), to = DateTime(2026, 12, 31);
      transactions.add(
        TransactionFiltered(
          categoryUlid: food.ulid,
          startDate: from,
          endDate: to,
          minAmount: 25000,
          maxAmount: 90000,
        ),
      );
      assets.add(
        const AssetFiltered(
          type: AssetType.cash,
          minBalance: 25000,
          maxBalance: 90000,
        ),
      );
      budgets.add(
        const BudgetFiltered(
          period: BudgetPeriod.monthly,
          minAmountLimit: 25000,
          maxAmountLimit: 900000,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        await c.read<CurrencyCubit>().setCurrency(CurrencyCode.usd),
        isTrue,
      );
      await tester.pumpAndSettle();

      final t = transactions.state, a = assets.state, b = budgets.state;
      expect((t.currentMinAmount, t.currentMaxAmount), (null, null));
      expect(
        (
          t.currentCategoryFilter,
          t.currentStartDateFilter,
          t.currentEndDateFilter,
        ),
        (food.ulid, from, to),
      );
      expect((a.currentMinBalance, a.currentMaxBalance), (null, null));
      expect(a.currentTypeFilter, AssetType.cash);
      expect((b.currentMinAmountLimit, b.currentMaxAmountLimit), (null, null));
      expect(b.currentPeriodFilter, BudgetPeriod.monthly);
      expect(t.transactions, hasLength(3));
      expect(a.assets, hasLength(3));
      expect(b.budgets, hasLength(1));
    });

    testWidgets('statistik tanpa kurs: porsi kategori tidak ditampilkan', (
      tester,
    ) async {
      await boot(tester, online: false);
      final home = Category(name: 'Rumah', type: CategoryType.expense.index);
      app.storage.box<Category>().put(home);
      final idr = app.storage.box<Asset>().getAll().first;
      for (final t in app.storage.box<Transaction>().getAll()) {
        app.storage.box<Transaction>().put(t..transactionDate = DateTime.now());
      }
      app.storage.box<Transaction>().put(
        Transaction(amountMinor: 5000, type: 1, transactionDate: DateTime.now())
          ..asset.target = idr
          ..category.target = home,
      );
      await open(tester, '/statistic');

      expect(find.text('Rumah'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      expect(find.text('—'), findsNWidgets(2));
    });

    testWidgets(
      'kurs dicoba lagi saat aplikasi dibuka kembali',
      (tester) async {
        await boot(tester, ratesAt: DateTime(2020));
        await open(tester, '/', resumeRun: () async {});
        final cubit = ctx(tester).read<CurrencyCubit>();
        // * Permintaan jaringan dibuat di zona uji: butuh pump, dan dibatasi
        Future<void> ratesDone() async {
          for (var i = 0; i < 50 && cubit.state.isLoadingRates; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 5)),
            );
            await tester.pump(const Duration(seconds: 1));
          }
          expect(cubit.state.isLoadingRates, isFalse);
        }

        await ratesDone();
        final loading = <bool>[];
        final sub = cubit.stream.listen((s) => loading.add(s.isLoadingRates));

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        unawaited(sub.cancel());

        expect(loading, contains(true));
        await ratesDone();
        await tester.pumpAndSettle();
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );
  });

  group('batas tepat pada nilai konversi', () {
    final rates = ExchangeRates(
      perUsd: const {
        CurrencyCode.usd: 1,
        CurrencyCode.idr: 16000,
        CurrencyCode.jpy: 160,
        CurrencyCode.eur: .8,
      },
      fetchedAt: DateTime(2026),
    );
    List<int> kept(
      List<int> rows,
      CurrencyCode from, {
      double? min,
      double? max,
    }) => arrangeByAmount<int>(
      rows,
      currencyOf: (_) => from,
      minorOf: (x) => x,
      main: CurrencyCode.idr,
      rates: rates,
      min: min,
      max: max,
      tieBreak: (a, b) => 0,
    );

    for (final (from, perMinor) in [
      (CurrencyCode.usd, 160),
      (CurrencyCode.jpy, 100),
      (CurrencyCode.eur, 200),
    ]) {
      test('tidak ada baris ${from.name} yang hilang', () {
        final lost = [
          for (var m = 1; m <= 20000; m++)
            if (kept(
              [m],
              from,
              min: (m * perMinor).toDouble(),
              max: (m * perMinor).toDouble(),
            ).isEmpty)
              m,
        ];
        expect(lost, isEmpty);
      });
    }

    test('satu rupiah di luar batas tetap disaring', () {
      expect(kept([100], CurrencyCode.usd, min: 16001), isEmpty);
      expect(kept([100], CurrencyCode.usd, max: 15999), isEmpty);
    });

    test('nilai konversi di atas 2^53 tidak membuat daftar gagal', () {
      expect(kept([1000000000000000], CurrencyCode.usd, min: 1), hasLength(1));
    });
  });

  test('transaksi tanpa aset bermata uang lama dihitung campuran', () async {
    final store = await ObjectBoxTestStore.open();
    addTearDown(store.close);
    final service = CurrencyMigrationService(store.storage)
      ..markStoredCurrency(CurrencyCode.idr);
    final versions = store.storage.box<DataVersion>()..removeAll();
    versions.put(DataVersion(version: 1));
    final box = store.storage.box<Transaction>();
    final orphan = Transaction(amountMinor: 900, type: 1);
    box.put(orphan);
    expect(service.hasOtherCurrencies(), isFalse);

    service.changeCurrency(CurrencyCode.usd);
    expect(service.hasOtherCurrencies(), isTrue);

    box.put(orphan..deletedAt = DateTime.now());
    expect(service.hasOtherCurrencies(), isFalse);
  });
}
