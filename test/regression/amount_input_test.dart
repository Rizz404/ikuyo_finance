// Regresi kolom nominal, lewat formulir asli sampai nilai yang tersimpan:
// kosong tidak menjadi 0, "12,50" tidak menjadi 1250, dan saldo negatif bisa
// disunting.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/shared/widgets/app_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mixed_currencies.dart';
import '../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApp app;
  late MixedData data;

  Future<void> boot() async {
    SharedPreferences.setMockInitialValues({
      StorageKeys.currency: 'idr',
      'cached_exchange_rates': '{"usd":1.0,"idr":16000.0,"jpy":160.0}',
      'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    rootBundle.clear();
    app = await TestApp.boot();
    data = MixedData(app.storage);
  }

  tearDown(() => app.close());

  Asset putAsset(String name, String currency, int opening) {
    final asset = Asset(
      name: name,
      type: 0,
      openingBalanceMinor: opening,
      currency: currency,
    )..balanceMinor = opening;
    app.storage.box<Asset>().put(asset);
    return asset;
  }

  Transaction putTransaction(Asset asset, int minor) {
    final row = Transaction(
      amountMinor: minor,
      type: 1,
      description: 'Lama',
      transactionDate: DateTime(2026, 12, 10),
      occurredOn: '2026-12-10',
      isAdjustment: false,
    )..asset.target = asset;
    app.storage.box<Transaction>().put(row);
    return row;
  }

  /// Aset kosong untuk tiap mata uang yang diuji
  Asset assetOf(String currency) => switch (currency) {
    'idr' => data.idr,
    'usd' => data.usd,
    'jpy' => data.jpy,
    _ => putAsset('Euro', currency, 0),
  };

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
    app.router.go(location, extra: extra);
    await tester.pumpAndSettle();
  }

  Finder field(String name) => find.byWidgetPredicate(
    (w) => w is FormBuilderTextField && w.name == name,
  );

  TextEditingController controller(WidgetTester tester, String name) => tester
      .widget<EditableText>(
        find.descendant(of: field(name), matching: find.byType(EditableText)),
      )
      .controller;

  String shown(WidgetTester tester, String name) =>
      controller(tester, name).text;

  /// Ganti isi terpilih dengan [text], seperti keyboard atau tempel
  Future<void> insert(WidgetTester tester, String name, String text) async {
    await tester.showKeyboard(field(name));
    final value = controller(tester, name).value;
    final selection = value.selection;
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: value.text.replaceRange(selection.start, selection.end, text),
        selection: TextSelection.collapsed(
          offset: selection.start + text.length,
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> backspace(WidgetTester tester, String name) async {
    await tester.showKeyboard(field(name));
    final value = controller(tester, name).value;
    final cursor = value.selection.end;
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: value.text.replaceRange(cursor - 1, cursor, ''),
        selection: TextSelection.collapsed(offset: cursor - 1),
      ),
    );
    await tester.pump();
  }

  Future<void> select(
    WidgetTester tester,
    String name,
    int start, [
    int? end,
  ]) async {
    await tester.showKeyboard(field(name));
    controller(tester, name).selection = TextSelection(
      baseOffset: start,
      extentOffset: end ?? start,
    );
    await tester.pump();
  }

  Future<void> clear(WidgetTester tester, String name) =>
      tester.enterText(field(name), '');

  Future<void> type(WidgetTester tester, String name, String keys) async {
    for (final key in keys.split('')) {
      await insert(tester, name, key);
    }
  }

  Future<void> submit(WidgetTester tester, [String? label]) async {
    final button = find.widgetWithText(AppButton, label ?? 'Save Changes');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  int? amountOf(Transaction t) =>
      app.storage.box<Transaction>().get(t.id)!.amountMinor;
  Asset assetRow(Asset a) => app.storage.box<Asset>().get(a.id)!;

  group('kosong saat mengubah', () {
    for (final (currency, minor) in [
      ('idr', 32000),
      ('usd', 1250),
      ('jpy', 400),
      ('eur', 1250),
    ]) {
      testWidgets('transaksi $currency ditolak dengan pesan', (tester) async {
        await boot();
        final row = putTransaction(assetOf(currency), minor);
        await open(tester, '/transaction/edit', row);

        await clear(tester, 'amount');
        await submit(tester);

        expect(find.text('Amount is required'), findsOneWidget);
        expect(amountOf(row), minor);
      });
    }

    testWidgets('saldo aset ditolak dengan pesan', (tester) async {
      await boot();
      final asset = putAsset('Bank Dua', 'usd', 1250);
      await open(tester, '/asset/edit', asset);

      await clear(tester, 'balance');
      await submit(tester);

      expect(find.text('Balance is required'), findsOneWidget);
      expect(assetRow(asset).openingBalanceMinor, 1250);
    });

    testWidgets('saldo aset yang memang 0 boleh dikosongkan', (tester) async {
      await boot();
      final asset = putAsset('Kosong', 'idr', 0);
      await open(tester, '/asset/edit', asset);

      await clear(tester, 'balance');
      await tester.enterText(field('name'), 'Kosong Baru');
      await submit(tester);

      expect(assetRow(asset).name, 'Kosong Baru');
      expect(assetRow(asset).openingBalanceMinor, 0);
    });

    testWidgets('batas anggaran ditolak dengan pesan', (tester) async {
      await boot();
      await open(tester, '/budget/edit', data.budget);

      await clear(tester, 'amountLimit');
      await submit(tester);

      expect(find.text('Budget limit is required'), findsOneWidget);
      expect(
        app.storage.box<Budget>().get(data.budget.id)!.amountLimitMinor,
        200000,
      );
    });

    testWidgets('salin banyak ditolak dengan pesan', (tester) async {
      await boot();
      await open(tester, '/transaction/bulk-copy');
      await tester.tap(find.text('Select one or more transactions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kopi').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();
      final before = app.storage.box<Transaction>().count();

      await clear(tester, 'amount');
      final save = find.byType(AppButton).last;
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Amount is required'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();

      expect(app.storage.box<Transaction>().count(), before);
    });

    testWidgets('item otomatis ditolak dengan pesan', (tester) async {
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

      await clear(tester, 'itemAmount');
      await submit(tester, 'Save');

      expect(find.text('Amount is required'), findsOneWidget);
      expect(
        app.storage.box<AutoTransactionItem>().get(item.id)!.amountMinor,
        1250,
      );
    });
  });

  group('diketik per karakter', () {
    for (final (currency, keys, text, minor) in [
      ('usd', '12.50', '12.50', 1250),
      ('usd', '12,50', '12.50', 1250),
      ('usd', '1234,5', '1,234.5', 123450),
      ('usd', '1234567.89', '1,234,567.89', 123456789),
      ('usd', ',5', '0.5', 50),
      ('usd', '12,5.0', '12.50', 1250),
      ('usd', '12,', '12.', 1200),
      ('eur', '12,50', '12,50', 1250),
      ('eur', '12.50', '12,50', 1250),
      ('eur', '1234567.89', '1.234.567,89', 123456789),
      // * Tanpa desimal: pemisah tidak muncul, angkanya terlihat apa adanya
      ('idr', '12500', '12.500', 12500),
      ('idr', '12.500', '12.500', 12500),
      ('jpy', '12500', '12,500', 12500),
      ('jpy', '1.2,3', '123', 123),
    ]) {
      testWidgets('$currency "$keys"', (tester) async {
        await boot();
        final row = putTransaction(assetOf(currency), 777);
        await open(tester, '/transaction/edit', row);

        await clear(tester, 'amount');
        await type(tester, 'amount', keys);
        expect(shown(tester, 'amount'), text);
        await submit(tester);

        expect(amountOf(row), minor);
      });
    }

    testWidgets('minus diabaikan di luar saldo', (tester) async {
      await boot();
      final row = putTransaction(data.usd, 777);
      await open(tester, '/transaction/edit', row);

      await clear(tester, 'amount');
      await type(tester, 'amount', '-5');
      expect(shown(tester, 'amount'), '5');
    });
  });

  group('kursor dan hapus', () {
    testWidgets('hapus melewati pemisah ribuan dan sisip di tengah', (
      tester,
    ) async {
      await boot();
      await open(tester, '/transaction/edit', putTransaction(data.usd, 777));
      await clear(tester, 'amount');

      await type(tester, 'amount', '1234');
      expect(shown(tester, 'amount'), '1,234');
      await backspace(tester, 'amount');
      expect(shown(tester, 'amount'), '123');
      await type(tester, 'amount', '45');
      expect(shown(tester, 'amount'), '12,345');

      await select(tester, 'amount', 1);
      await insert(tester, 'amount', '9');
      expect(shown(tester, 'amount'), '192,345');
      expect(controller(tester, 'amount').selection.end, 2);

      // * Tepat setelah pemisah ribuan: hanya kursornya yang mundur
      await select(tester, 'amount', 4);
      await backspace(tester, 'amount');
      expect(shown(tester, 'amount'), '192,345');
      expect(controller(tester, 'amount').selection.end, 3);
    });

    testWidgets('desimal lengkap: pemisah kedua diabaikan, bisa dihapus', (
      tester,
    ) async {
      await boot();
      await open(tester, '/transaction/edit', putTransaction(data.usd, 1250));

      expect(shown(tester, 'amount'), '12.50');
      await select(tester, 'amount', 5);
      await type(tester, 'amount', ',.');
      expect(shown(tester, 'amount'), '12.50');
      expect(controller(tester, 'amount').selection.end, 5);

      for (final left in ['12.5', '12.', '12', '1', '']) {
        await backspace(tester, 'amount');
        expect(shown(tester, 'amount'), left);
      }
    });

    testWidgets('mengganti pemisah desimal yang terpilih', (tester) async {
      await boot();
      await open(tester, '/transaction/edit', putTransaction(data.usd, 1250));

      await select(tester, 'amount', 2, 3);
      await insert(tester, 'amount', ',');
      expect(shown(tester, 'amount'), '12.50');
      expect(controller(tester, 'amount').selection.end, 3);
    });
  });

  group('ditempel', () {
    for (final (currency, pasted, text, minor) in [
      for (final (pasted, us, eu, minor) in [
        ('1,234.50', '1,234.50', '1.234,50', 123450),
        ('1.234,50', '1,234.50', '1.234,50', 123450),
        ('12,50', '12.50', '12,50', 1250),
        ('12.50', '12.50', '12,50', 1250),
        ('1.234.567', '1,234,567', '1.234.567', 123456700),
        ('1,234,567', '1,234,567', '1.234.567', 123456700),
        ('1 234,50', '1,234.50', '1.234,50', 123450),
        ('0,125', '0.12', '0,12', 12),
        ('Rp. 12.500,00', '12,500.00', '12.500,00', 1250000),
      ]) ...[('usd', pasted, us, minor), ('eur', pasted, eu, minor)],
      // * Bisa dibaca dua cara: ikut pemisah mata uang kolomnya
      ('usd', '1,234', '1,234', 123400),
      ('usd', '1.234', '1.23', 123),
      ('eur', '1.234', '1.234', 123400),
      ('eur', '1,234', '1,23', 123),
      // * Tanpa desimal: pecahannya dibuang, bukan digabung
      for (final currency in ['idr', 'jpy']) ...[
        (currency, '12,50', '12', 12),
        (currency, '12.50', '12', 12),
        (
          currency,
          'Rp 12.500,00',
          currency == 'idr' ? '12.500' : '12,500',
          12500,
        ),
        (currency, '12,500.00', currency == 'idr' ? '12.500' : '12,500', 12500),
      ],
      // * Tiga angka di belakang pemisah pasti ribuan di sini
      ('idr', '12.500', '12.500', 12500),
      ('idr', '12,500', '12.500', 12500),
      ('jpy', '12,500', '12,500', 12500),
      ('jpy', '12.500', '12,500', 12500),
    ]) {
      testWidgets('$currency "$pasted"', (tester) async {
        await boot();
        final row = putTransaction(assetOf(currency), 777);
        await open(tester, '/transaction/edit', row);

        // * Menimpa isi lama yang terpilih semua
        await select(tester, 'amount', 0, shown(tester, 'amount').length);
        await insert(tester, 'amount', pasted);
        expect(shown(tester, 'amount'), text);
        await submit(tester);

        expect(amountOf(row), minor);
      });
    }

    testWidgets('menimpa isi yang mirip tidak dikira menghapus', (
      tester,
    ) async {
      await boot();
      await open(tester, '/transaction/edit', putTransaction(data.usd, 777));
      await clear(tester, 'amount');
      await type(tester, 'amount', '8500');
      await select(tester, 'amount', 0, 5);

      await insert(tester, 'amount', '8,50');
      expect(shown(tester, 'amount'), '8.50');
    });

    testWidgets('di belakang angka yang sudah ada', (tester) async {
      await boot();
      await open(tester, '/transaction/edit', putTransaction(data.usd, 777));
      await clear(tester, 'amount');
      await type(tester, 'amount', '1234');

      await insert(tester, 'amount', ',50');
      expect(shown(tester, 'amount'), '1,234.50');
      // * Desimal kedua tidak punya arti: tempelannya ditolak
      await insert(tester, 'amount', '7,50');
      expect(shown(tester, 'amount'), '1,234.50');
    });

    testWidgets('teks yang bukan satu angka ditolak', (tester) async {
      await boot();
      await open(tester, '/transaction/edit', putTransaction(data.usd, 1250));

      await select(tester, 'amount', 0, 5);
      await insert(tester, 'amount', '27.12.26');
      expect(shown(tester, 'amount'), '12.50');
    });
  });

  group('saldo negatif', () {
    for (final (currency, text) in [
      ('idr', '-5.000'),
      ('usd', '-50.00'),
      ('jpy', '-5,000'),
      ('eur', '-50,00'),
    ]) {
      testWidgets('$currency: ganti nama tidak mengubah saldo', (tester) async {
        await boot();
        final asset = putAsset('Kartu', currency, -5000);
        await open(tester, '/asset/edit', asset);

        expect(shown(tester, 'balance'), text);
        await tester.enterText(field('name'), 'Kartu Baru');
        await submit(tester);

        expect(assetRow(asset).name, 'Kartu Baru');
        expect(assetRow(asset).openingBalanceMinor, -5000);
      });
    }

    for (final (currency, keys, text, minor) in [
      ('idr', '-5001', '-5.001', -5001),
      ('usd', '-1234,56', '-1,234.56', -123456),
      ('jpy', '-5001', '-5,001', -5001),
      ('eur', '-1234.56', '-1.234,56', -123456),
      ('idr', '5-001', '5.001', 5001),
    ]) {
      testWidgets('$currency diketik "$keys"', (tester) async {
        await boot();
        final asset = putAsset('Kartu', currency, 777);
        await open(tester, '/asset/edit', asset);

        await clear(tester, 'balance');
        await type(tester, 'balance', keys);
        expect(shown(tester, 'balance'), text);
        await submit(tester);

        expect(assetRow(asset).openingBalanceMinor, minor);
      });
    }

    testWidgets('ditempel, ditambah di depan, dan dihapus', (tester) async {
      await boot();
      await open(tester, '/asset/edit', putAsset('Kartu', 'idr', 777));

      await select(tester, 'balance', 0, 3);
      await insert(tester, 'balance', '-5.001');
      expect(shown(tester, 'balance'), '-5.001');
      await select(tester, 'balance', 1);
      await backspace(tester, 'balance');
      expect(shown(tester, 'balance'), '5.001');
      await select(tester, 'balance', 0);
      await insert(tester, 'balance', '-');
      expect(shown(tester, 'balance'), '-5.001');
      expect(controller(tester, 'balance').selection.end, 1);
    });

    testWidgets('saldo yang tidak diubah tidak ditulis ulang', (tester) async {
      await boot();
      final asset = putAsset('Kartu', 'usd', -5000);
      await open(tester, '/asset/edit', asset);

      // * Saldo berubah di belakang layar, mis. dari jadwal otomatis
      putTransaction(asset, 250);
      await submit(tester);

      expect(assetRow(asset).openingBalanceMinor, -5000);
    });

    testWidgets('hanya "-" ditolak', (tester) async {
      await boot();
      final asset = putAsset('Kartu', 'idr', 777);
      await open(tester, '/asset/edit', asset);

      await clear(tester, 'balance');
      await type(tester, 'balance', '-');
      await submit(tester);

      expect(find.text('Balance is not valid'), findsOneWidget);
      expect(assetRow(asset).openingBalanceMinor, 777);
    });

    testWidgets('aset baru tetap menolak minus', (tester) async {
      await boot();
      await open(tester, '/asset/add');

      await type(tester, 'balance', '-5');
      expect(shown(tester, 'balance'), '5');
    });
  });

  group('batas nominal di formulir', () {
    for (final (currency, over) in [
      ('idr', '1000000000000001'),
      ('usd', '10000000000000.01'),
    ]) {
      testWidgets('transaksi $currency di atas 10^15 ditolak', (tester) async {
        await boot();
        final row = putTransaction(assetOf(currency), 777);
        await open(tester, '/transaction/edit', row);

        await tester.enterText(field('amount'), over);
        await submit(tester);

        expect(find.text('The amount is too large'), findsOneWidget);
        expect(amountOf(row), 777);
      });
    }

    testWidgets('saldo dan anggaran di atas 10^15 ditolak', (tester) async {
      await boot();
      final asset = putAsset('Kartu', 'idr', 777);
      await open(tester, '/asset/edit', asset);
      await tester.enterText(field('balance'), '-1000000000000001');
      await submit(tester);
      expect(find.text('The amount is too large'), findsOneWidget);
      expect(assetRow(asset).openingBalanceMinor, 777);

      app.router.go('/budget/edit', extra: data.budget);
      await tester.pumpAndSettle();
      await tester.enterText(field('amountLimit'), '1000000000000001');
      await submit(tester);
      expect(find.text('The amount is too large'), findsOneWidget);
    });

    for (final minor in [0, -5000, 2000000000000001]) {
      testWidgets('nominal lama $minor: bagian lain tetap bisa diubah', (
        tester,
      ) async {
        await boot();
        final row = putTransaction(data.usd, minor);
        await open(tester, '/transaction/edit', row);

        await tester.enterText(field('description'), 'Baru');
        await submit(tester);

        expect(app.storage.box<Transaction>().get(row.id)!.description, 'Baru');
        expect(amountOf(row), minor);
      });
    }
  });
}
