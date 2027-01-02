// Bagian 8 di layar: nominal yang diketik mengikuti mata uang aset, dan total
// ditandai perkiraan atau dipisah per mata uang.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/storage/data_version.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/shared/widgets/app_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/mixed_currencies.dart';
import '../../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApp app;
  late MixedData data;

  Future<void> boot({
    CurrencyCode main = CurrencyCode.idr,
    bool online = true,
  }) async {
    SharedPreferences.setMockInitialValues({
      StorageKeys.currency: main.name,
      if (online) ...{
        'cached_exchange_rates': '{"usd":1.0,"idr":16000.0,"jpy":160.0}',
        'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
      },
    });
    rootBundle.clear();
    app = await TestApp.boot(rates: online ? testRates : null);
    data = MixedData(
      app.storage,
      main: main,
      day: DateTime(DateTime.now().year, DateTime.now().month),
    );
  }

  tearDown(() => app.close());

  Future<void> open(
    WidgetTester tester,
    String location, [
    Object? extra,
  ]) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app.build());
    await tester.pumpAndSettle();
    if (extra == null) {
      app.router.go(location);
    } else {
      app.router.go(location, extra: extra);
    }
    await tester.pumpAndSettle();
  }

  Finder field(String name) => find.byWidgetPredicate(
    (w) => w is FormBuilderTextField && w.name == name,
  );

  String? value(WidgetTester tester, String name) =>
      tester
              .state<FormBuilderState>(find.byType(FormBuilder))
              .fields[name]
              ?.value
          as String?;

  Future<void> pick(WidgetTester tester, String label, String option) async {
    await tester.tap(find.text(label).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester, String button) async {
    final finder = find.widgetWithText(AppButton, button);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  Transaction reload(Transaction t) =>
      app.storage.box<Transaction>().get(t.id)!;

  for (final (main, asset, typed, minor) in [
    (CurrencyCode.idr, 'Bank', '12.50', 1250),
    (CurrencyCode.usd, 'Dompet', '12.500', 12500),
  ]) {
    testWidgets('tambah: aset $asset dengan utama ${main.name}', (
      tester,
    ) async {
      await boot(main: main);
      await open(tester, '/transaction/add');

      await pick(tester, 'Select asset', asset);
      await tester.enterText(field('amount'), typed);
      await submit(tester, 'Add Transaction');

      final made = app.storage.box<Transaction>().getAll().last;
      expect(made.amountMinor, minor);
      expect(made.asset.target!.name, asset);
    });
  }

  testWidgets('ubah: nominal tersimpan tampil dalam mata uang asetnya', (
    tester,
  ) async {
    await boot();
    await open(tester, '/transaction/edit', data.coffee);

    expect(value(tester, 'amount'), '1.50');
    await tester.enterText(field('amount'), '2.25');
    await submit(tester, 'Save Changes');

    expect(reload(data.coffee).amountMinor, 225);
  });

  testWidgets('ubah: pindah mata uang mengosongkan nominal dan mewajibkannya', (
    tester,
  ) async {
    await boot();
    await open(tester, '/transaction/edit', data.lunch);

    await tester.tap(find.byIcon(Icons.clear).first);
    await tester.pumpAndSettle();
    await pick(tester, 'Select asset', 'Bank');

    expect(value(tester, 'amount'), isEmpty);
    expect(find.textContaining('Enter the amount in USD'), findsOneWidget);
    await submit(tester, 'Save Changes');
    expect(reload(data.lunch).asset.targetId, data.idr.id);
    expect(reload(data.lunch).amountMinor, 32000);

    await tester.enterText(field('amount'), '2.00');
    await submit(tester, 'Save Changes');
    expect(reload(data.lunch).asset.targetId, data.usd.id);
    expect(reload(data.lunch).amountMinor, 200);
  });

  testWidgets('edit saldo aset USD dengan utama IDR', (tester) async {
    await boot();
    final asset = app.storage.box<Asset>().get(data.usd.id)!
      ..balanceMinor = 1850;
    await open(tester, '/asset/edit', asset);

    expect(value(tester, 'balance'), '18.50');
    await tester.enterText(field('balance'), '100.25');
    await submit(tester, 'Save Changes');

    expect(
      app.storage.box<Asset>().get(data.usd.id)!.openingBalanceMinor,
      10025 + 150,
    );
  });

  testWidgets('salin banyak memakai mata uang tiap aset', (tester) async {
    await boot();
    await open(tester, '/transaction/bulk-copy');

    await tester.tap(find.text('Select one or more transactions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kopi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nasi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    final save = find.widgetWithText(AppButton, 'Save 2 Transactions');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    final copies = app.storage.box<Transaction>().getAll().skip(3).toList();
    expect(
      {for (final t in copies) t.description: t.amountMinor},
      {'Kopi': 150, 'Nasi': 32000},
    );
  });

  testWidgets('item otomatis: pindah mata uang mewajibkan nominal baru', (
    tester,
  ) async {
    await boot();
    final group = AutoTransactionGroup(name: 'G', startDate: DateTime.now());
    app.storage.box<AutoTransactionGroup>().put(group);
    final item = AutoTransactionItem(type: 1, amountMinor: 1250)
      ..group.target = group
      ..asset.target = data.usd;
    app.storage.box<AutoTransactionItem>().put(item);
    await open(tester, '/auto-transaction');
    app.router.push(
      '/auto-transaction/items/edit',
      extra: {'group': group, 'item': item},
    );
    await tester.pumpAndSettle();

    expect(value(tester, 'itemAmount'), '12.50');
    await tester.tap(find.byIcon(Icons.clear).first);
    await tester.pumpAndSettle();
    await pick(tester, 'Select asset', 'Dompet');

    expect(value(tester, 'itemAmount'), isEmpty);
    await submit(tester, 'Save');
    AutoTransactionItem stored() =>
        app.storage.box<AutoTransactionItem>().get(item.id)!;
    expect(
      (stored().asset.targetId, stored().amountMinor),
      (data.usd.id, 1250),
    );

    await tester.enterText(field('itemAmount'), '20.000');
    await submit(tester, 'Save');
    expect(
      (stored().asset.targetId, stored().amountMinor),
      (data.idr.id, 20000),
    );
  });

  testWidgets('anggaran: ganti mata uang mewajibkan batas baru', (
    tester,
  ) async {
    await boot(main: CurrencyCode.usd);
    await open(tester, '/budget/edit', data.budget);

    expect(value(tester, 'amountLimit'), '200.000');
    await pick(tester, 'IDR (Rp)', 'USD (\$)');

    expect(value(tester, 'amountLimit'), isEmpty);
    await tester.enterText(field('amountLimit'), '12.50');
    await submit(tester, 'Save Changes');

    final stored = app.storage.box<Budget>().getAll().single;
    expect((stored.currency, stored.amountLimitMinor), ('usd', 1250));
  });

  testWidgets('aset yang punya riwayat: mata uangnya terkunci', (tester) async {
    await boot();
    final asset = app.storage.box<Asset>().get(data.usd.id)!
      ..balanceMinor = 1850;
    await open(tester, '/asset/edit', asset);

    expect(find.textContaining('cannot be changed once'), findsOneWidget);
    await tester.tap(find.text('USD (\$)'));
    await tester.pumpAndSettle();
    expect(find.text('JPY (¥)'), findsNothing);
  });

  testWidgets('transaksi tanpa aset hanya ke aset bermata uang sama', (
    tester,
  ) async {
    await boot(main: CurrencyCode.usd);
    final orphan = Transaction(amountMinor: 900, type: 1, description: 'Lama');
    app.storage.box<Transaction>().put(orphan);
    // * Data lama dalam IDR, walau mata uang utama sudah USD
    app.storage.box<DataVersion>().removeAll();
    app.storage.box<DataVersion>().put(
      DataVersion(version: 1, legacyCurrency: 'idr'),
    );
    await open(tester, '/orphan-transactions');

    expect(find.textContaining('Rp 900'), findsOneWidget);
    await tester.tap(find.byKey(const Key('orphan_asset')));
    await tester.pumpAndSettle();
    expect(find.text('Dompet'), findsWidgets);
    expect(find.text('Bank'), findsNothing);
    expect(find.text('Koper'), findsNothing);
  });

  testWidgets('perbaikan pemasukan menunjukkan saldo dalam mata uang aset', (
    tester,
  ) async {
    await boot();
    app.storage.box<Transaction>().put(
      Transaction(amountMinor: 250, type: 0, description: 'Entah')
        ..asset.target = data.usd,
    );
    await open(tester, '/data-check');

    await tester.tap(find.textContaining('Entah'));
    await tester.pumpAndSettle();
    expect(find.textContaining(r'$ 2.50'), findsWidgets);
    await tester.tap(find.byKey(const Key('fix_is_expense')));
    await tester.pumpAndSettle();
    // * 20,00 - 1,50 + 2,50 = 21,00; sebagai pengeluaran jadi 16,00
    expect(find.textContaining(r'$ 21.00'), findsOneWidget);
    expect(find.textContaining(r'$ 16.00'), findsOneWidget);
    await tester.tap(find.byKey(const Key('fix_keep_balance')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    expect(
      app.storage.box<Asset>().get(data.usd.id)!.openingBalanceMinor,
      2000 + 500,
    );
  });

  testWidgets('total aset ditandai perkiraan, saldo tetap per aset', (
    tester,
  ) async {
    await boot();
    await open(tester, '/asset');

    expect(find.text('Rp 68.000'), findsOneWidget);
    expect(find.text(r'$ 18.50'), findsOneWidget);
    expect(find.text('¥ 2,600'), findsOneWidget);
    await tester.tap(find.text('Statistic'));
    await tester.pumpAndSettle();
    expect(find.text('≈ Rp 624.000'), findsNWidgets(2));
    expect(find.textContaining('Estimate, rates from'), findsOneWidget);
  });

  testWidgets('tanpa kurs: total per mata uang, dengan keterangan', (
    tester,
  ) async {
    await boot(online: false);
    await open(tester, '/asset');
    await tester.tap(find.text('Statistic'));
    await tester.pumpAndSettle();

    expect(find.textContaining('≈'), findsNothing);
    expect(find.text(r'Rp 68.000 · $ 18.50 · ¥ 2,600'), findsWidgets);
    expect(find.textContaining('No exchange rates yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // * Font test jauh lebih lebar daripada font asli, jadi yang dinilai hanya
  // * widget total; tata letak lain diperiksa di perangkat
  const totalWidgets = [
    'daily_transaction_view',
    'monthly_transaction_view',
    'calendar_transaction_view',
    'statistic_content_view',
    'statistic_chart_view',
    'category_summary_list',
    'asset_statistic_view',
    'budget_card',
    'rate_note',
  ];

  for (final online in [true, false]) {
    testWidgets('total panjang tidak meluber, kurs: $online', (tester) async {
      await boot(online: online);
      for (final asset in app.storage.box<Asset>().getAll()) {
        app.storage.box<Transaction>().put(
          Transaction(amountMinor: 987654321, type: 1, description: 'Besar')
            ..asset.target = asset
            ..category.target = data.food,
        );
      }
      // * Lebar ponsel: 360 dp
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final overflowed = <String>[];
      final report = FlutterError.onError;
      FlutterError.onError = (details) {
        final text = details.toString();
        if (!text.contains('overflowed')) return report!(details);
        overflowed.addAll(totalWidgets.where(text.contains));
      };

      await tester.pumpWidget(app.build());
      await tester.pumpAndSettle();
      Future<void> show(Finder tab) async {
        await tester.tap(tab);
        await tester.pumpAndSettle();
      }

      for (final route in ['/', '/statistic', '/asset']) {
        app.router.go(route);
        await tester.pumpAndSettle();
      }
      await show(find.text('Statistic'));
      app.router.go('/');
      await tester.pumpAndSettle();
      await show(find.text('Monthly').first);
      await show(find.text('Calendar').first);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      FlutterError.onError = report;

      expect(overflowed, isEmpty);
    });
  }
  testWidgets('semua layar tetap terbuka tanpa kurs', (tester) async {
    await boot(online: false);
    await open(tester, '/');
    for (final route in [
      '/statistic',
      '/asset',
      '/other',
      '/data-check',
      '/export',
    ]) {
      app.router.go(route);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: route);
    }
    app.router.go('/other');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Budget').first);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('progress cannot be calculated'),
      findsOneWidget,
    );
    expect(app.storage.box<Budget>().count(), 1);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });
}
