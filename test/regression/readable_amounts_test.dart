// Teks sekunder terbaca, tanda +/- di total campuran, dan penanda filter yang
// hanya menyala kalau ada yang berbeda dari bawaan.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/core/theme/app_theme.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/budget/bloc/budget_bloc.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/bloc/transaction_bloc.dart';
import 'package:ikuyo_finance/features/transaction/models/get_transactions_params.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/widgets/transaction_tile.dart';
import 'package:ikuyo_finance/shared/widgets/app_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mixed_currencies.dart';
import '../support/test_app.dart';

double contrast(Color foreground, Color background) {
  final a = foreground.computeLuminance(), b = background.computeLuminance();
  return ((a > b ? a : b) + 0.05) / ((a > b ? b : a) + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApp app;
  late MixedData data;

  Future<void> boot({bool online = true, ThemeMode? theme}) async {
    SharedPreferences.setMockInitialValues({
      StorageKeys.currency: 'idr',
      if (theme != null) StorageKeys.themeMode: theme.name,
      if (online) ...{
        'cached_exchange_rates': '{"usd":1.0,"idr":16000.0,"jpy":160.0}',
        'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
      },
    });
    rootBundle.clear();
    app = await TestApp.boot();
    addTearDown(app.close);
    data = MixedData(app.storage);
  }

  Future<void> open(WidgetTester tester, [String location = '/']) async {
    tester.view.physicalSize = const Size(1600, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app.build());
    await tester.pumpAndSettle();
    app.router.go(location);
    await tester.pumpAndSettle();
  }

  /// Transaksi bertanggal hari ini, supaya tampil di bulan berjalan
  void today() {
    final box = app.storage.box<Transaction>();
    for (final t in box.getAll()) {
      box.put(t..transactionDate = DateTime.now());
    }
  }

  void add(Transaction row) =>
      app.storage.box<Transaction>().put(row..transactionDate = DateTime.now());

  group('kontras teks sekunder', () {
    for (final (name, theme) in [
      ('terang', AppTheme.lightTheme),
      ('gelap', AppTheme.darkTheme),
    ]) {
      test('token teks sekunder minimal 4,5:1, tema $name', () {
        final scheme = theme.colorScheme;
        final header = scheme.surfaceContainerHighest.withValues(alpha: 0.5);
        for (final (where, background) in [
          ('surface', scheme.surface),
          ('scaffold', theme.scaffoldBackgroundColor),
          ('surfaceContainerHighest', scheme.surfaceContainerHighest),
          (
            'header di kartu',
            Color.alphaBlend(header, scheme.surface),
          ),
          (
            'header di scaffold',
            Color.alphaBlend(header, theme.scaffoldBackgroundColor),
          ),
          // * Label netral di atas rona warnanya sendiri (mis. "Nonaktif")
          (
            'label netral',
            Color.alphaBlend(
              scheme.onSurfaceVariant.withValues(alpha: 0.15),
              scheme.surface,
            ),
          ),
        ]) {
          expect(
            contrast(scheme.onSurfaceVariant, background),
            greaterThanOrEqualTo(4.5),
            reason: where,
          );
          expect(
            contrast(theme.textTheme.labelSmall!.color!, background),
            greaterThanOrEqualTo(4.5),
            reason: 'labelSmall di $where',
          );
        }
      });
    }

    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('baris transaksi dan kartu anggaran, ${mode.name}', (
        tester,
      ) async {
        await boot(online: false, theme: mode);
        today();
        await open(tester);

        void readable(Finder finder) {
          final element = tester.element(finder);
          final color = tester.widget<Text>(finder).style!.color!;
          expect(
            contrast(color, Theme.of(element).colorScheme.surface),
            greaterThanOrEqualTo(4.5),
            reason: tester.widget<Text>(finder).data,
          );
        }

        final tile = find.widgetWithText(TransactionTile, 'Nasi');
        final date = app.storage
            .box<Transaction>()
            .get(data.lunch.id)!
            .transactionDate!;
        readable(find.descendant(of: tile, matching: find.text('Dompet')));
        readable(
          find.descendant(
            of: tile,
            matching: find.text(
              '${date.hour.toString().padLeft(2, '0')}:'
              '${date.minute.toString().padLeft(2, '0')}',
            ),
          ),
        );

        app.router.go('/other');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Budget').first);
        await tester.pumpAndSettle();
        readable(find.textContaining('Rp 200.000').last);
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
      });
    }
  });

  group('tanda pada total', () {
    Future<BuildContext> context(WidgetTester tester) async {
      await open(tester);
      return tester.element(find.byType(TabBar).first);
    }

    MoneyTotal total(BuildContext context, Map<CurrencyCode, int> parts) {
      final bag = MoneyBag();
      parts.forEach(bag.add);
      return context.totalOf(bag);
    }

    testWidgets('dengan kurs: tanda setelah ≈', (tester) async {
      await boot();
      final c = await context(tester);
      final mixed = total(c, {CurrencyCode.idr: 30077, CurrencyCode.usd: 100});
      final negative = total(c, {
        CurrencyCode.idr: -62077,
        CurrencyCode.usd: 100,
      });

      expect(c.formatTotal(mixed, sign: '+'), '≈ +Rp 46.077');
      expect(c.formatTotal(mixed, sign: '-'), '≈ -Rp 46.077');
      expect(c.formatTotal(mixed, net: true), '≈ +Rp 46.077');
      expect(c.formatTotal(negative, net: true), '≈ -Rp 46.077');
      expect(c.formatTotal(mixed), '≈ Rp 46.077');
    });

    testWidgets('tanpa kurs: tanda di setiap bagian', (tester) async {
      await boot(online: false);
      final c = await context(tester);
      final spent = total(c, {
        CurrencyCode.idr: 32000,
        CurrencyCode.usd: 275,
        CurrencyCode.jpy: 400,
      });
      final net = total(c, {CurrencyCode.idr: -32000, CurrencyCode.usd: 275});

      expect(
        c.formatTotal(spent, sign: '-'),
        r'-Rp 32.000 · -$ 2.75 · -¥ 400',
      );
      expect(c.formatTotal(net, net: true), r'-Rp 32.000 · +$ 2.75');
    });

    testWidgets('satu mata uang tetap, nol tanpa tanda', (tester) async {
      await boot();
      final c = await context(tester);
      final plus = total(c, {CurrencyCode.idr: 1000});
      final minus = total(c, {CurrencyCode.idr: -32000});
      final zero = total(c, {});

      expect(c.formatTotal(plus, sign: '+'), '+Rp 1.000');
      expect(c.formatTotal(plus, sign: '-'), '-Rp 1.000');
      expect(c.formatTotal(plus, net: true), '+Rp 1.000');
      expect(c.formatTotal(minus, net: true), 'Rp -32.000');
      expect(c.formatTotal(zero, sign: '+'), 'Rp 0');
      expect(c.formatTotal(zero, net: true), 'Rp 0');
    });

    for (final (online, expense, income, balance) in [
      (true, '≈ -Rp 116.000', '≈ +Rp 80.000', '≈ -Rp 36.000'),
      (
        false,
        r'-Rp 32.000 · -$ 2.75 · -¥ 400',
        r'+$ 5.00',
        r'-Rp 32.000 · +$ 2.25 · -¥ 400',
      ),
    ]) {
      testWidgets('harian, bulanan, kalender, kurs: $online', (tester) async {
        await boot(online: online);
        today();
        add(
          Transaction(amountMinor: 125, type: 1, description: 'Teh')
            ..asset.target = data.usd
            ..category.target = data.food,
        );
        add(
          Transaction(
              amountMinor: 500,
              type: CategoryType.income.index,
              description: 'Upah',
            )
            ..asset.target = data.usd
            ..category.target = data.salary,
        );
        await open(tester);

        expect(find.text(expense), findsOneWidget);
        // * Tanpa kurs, total satu mata uang sama dengan baris transaksinya
        final incomes = online ? 1 : 2;
        expect(find.text(income), findsNWidgets(incomes));

        await tester.tap(find.text('Calendar'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('${DateTime.now().day}').first);
        await tester.pumpAndSettle();
        expect(find.text(expense), findsOneWidget);
        expect(find.text(income), findsNWidgets(incomes));
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Monthly'));
        await tester.pumpAndSettle();
        app.router.go('/');
        tester
            .element(find.byType(TabBar).first)
            .read<TransactionBloc>()
            .add(TransactionYearChanged(year: DateTime.now().year));
        await tester.pumpAndSettle();
        expect(find.text(balance), findsOneWidget);
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
      });
    }
  });

  group('penanda filter', () {
    const marker = 'Filter & sorting active';

    bool badge(WidgetTester tester) =>
        tester.widget<Badge>(find.byType(Badge).first).isLabelVisible;

    testWidgets('transaksi: hanya kalau berbeda dari bawaan', (tester) async {
      await boot();
      today();
      await open(tester);
      final bloc = tester
          .element(find.byType(TabBar).first)
          .read<TransactionBloc>();

      Future<void> send(TransactionEvent event) async {
        bloc.add(event);
        await tester.pumpAndSettle();
      }

      void shows(bool on, String reason) {
        expect(badge(tester), on, reason: reason);
        expect(
          find.text(marker),
          on ? findsOneWidget : findsNothing,
          reason: reason,
        );
      }

      shows(false, 'baru dibuka');
      await tester.tap(find.byType(Badge).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppButton).last);
      await tester.pumpAndSettle();
      shows(false, 'diterapkan tanpa mengubah apa pun');

      await send(const TransactionSorted(sortBy: TransactionSortBy.amount));
      shows(true, 'urutan nominal');
      await send(
        const TransactionSorted(
          sortBy: TransactionSortBy.transactionDate,
          sortOrder: SortOrder.ascending,
        ),
      );
      shows(true, 'urutan terlama');
      await send(const TransactionFilterCleared());
      shows(false, 'direset');

      await send(TransactionFiltered(assetUlid: data.idr.ulid));
      shows(true, 'filter aset');
      await send(const TransactionFilterCleared());

      await send(const TransactionFiltered());
      shows(true, 'semua tanggal');
      await send(const TransactionFilterCleared());

      final now = DateTime.now();
      await send(
        TransactionFiltered(
          startDate: DateTime(now.year, now.month, 2),
          endDate: DateTime(now.year, now.month, 20),
        ),
      );
      shows(true, 'rentang tanggal');
      await send(TransactionMonthChanged(month: DateTime(now.year - 1, 3)));
      shows(false, 'pindah bulan');
      await send(TransactionYearChanged(year: now.year - 1));
      shows(false, 'pindah tahun');
    });

    testWidgets('formulir item otomatis tidak memfilter daftar transaksi', (
      tester,
    ) async {
      await boot();
      today();
      final group = AutoTransactionGroup(name: 'G', startDate: DateTime.now());
      app.storage.box<AutoTransactionGroup>().put(group);
      await open(tester);

      app.router.push('/auto-transaction/items/add', extra: group);
      await tester.pumpAndSettle();
      app.router.pop();
      await tester.pumpAndSettle();

      expect(badge(tester), isFalse);
      expect(find.text(marker), findsNothing);
    });

    testWidgets('anggaran dan kategori: tab bukan filter', (tester) async {
      await boot();
      await open(tester, '/other');

      for (final (route, tab) in [
        ('/budget', 'Monthly'),
        ('/categories', 'Expense'),
      ]) {
        app.router.push(route);
        await tester.pumpAndSettle();
        expect(badge(tester), isFalse, reason: route);
        await tester.tap(find.widgetWithText(Tab, tab));
        await tester.pumpAndSettle();
        expect(badge(tester), isFalse, reason: '$route tab $tab');

        app.router.pop();
        await tester.pumpAndSettle();
        app.router.push(route);
        await tester.pumpAndSettle();
        expect(badge(tester), isFalse, reason: '$route dibuka lagi');
        app.router.pop();
        await tester.pumpAndSettle();
      }

      app.router.push('/budget');
      await tester.pumpAndSettle();
      tester
          .element(find.byType(TabBar).first)
          .read<BudgetBloc>()
          .add(BudgetFiltered(categoryUlid: data.food.ulid));
      await tester.pumpAndSettle();
      expect(badge(tester), isTrue);
    });
  });
}
