// Temuan audit layar: angka, label, pencarian, dan layout sempit.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/service/exchange_rate_service.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/asset/widgets/asset_card.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/budget/widgets/budget_card.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/category/widgets/category_card.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/widgets/transaction_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mixed_currencies.dart';
import '../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApp app;
  late MixedData data;

  // * Font asli supaya lebar teks mendekati perangkat
  setUpAll(() async {
    Future<void> load(String family, String source) async {
      final loader = FontLoader(family);
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        loader.addFont(
          File(
            'assets/fonts/$source/$source-$weight.ttf',
          ).readAsBytes().then((b) => ByteData.sublistView(b)),
        );
      }
      await loader.load();
    }

    await load('Inter', 'Inter');
    await load('Poppins', 'Poppins');
    await load('Roboto', 'Inter');
    await load('FlutterTest', 'Inter');
  });

  Future<void> boot({bool online = true}) async {
    SharedPreferences.setMockInitialValues({
      'currency': 'idr',
      if (online) ...{
        'cached_exchange_rates': '{"usd":1.0,"idr":16000.0,"jpy":160.0}',
        'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
      },
    });
    rootBundle.clear();
    final prefs = await SharedPreferences.getInstance();
    app = await TestApp.boot(rates: ExchangeRateService(prefs).cached);
    data = MixedData(
      app.storage,
      day: DateTime(DateTime.now().year, DateTime.now().month),
    );
  }

  tearDown(() => app.close());

  Future<void> open(
    WidgetTester tester,
    String location, {
    Object? extra,
    Size size = const Size(600, 2000),
    double scale = 1,
    Locale locale = const Locale('en', 'US'),
  }) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(app.build(locale: locale));
    await tester.pumpAndSettle();
    app.router.go(location, extra: extra);
    await tester.pumpAndSettle();
  }

  Future<void> settleToasts(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  void addExpense(Asset asset, int minor, {DateTime? at, String? description}) {
    final when = at ?? DateTime.now();
    app.storage.box<Transaction>().put(
      Transaction(
          amountMinor: minor,
          type: CategoryType.expense.index,
          description: description ?? 'x',
          transactionDate: when,
        )
        ..asset.target = asset
        ..category.target = data.food,
    );
  }

  testWidgets('statistik aset: persentase dibagi jumlah saldo positif', (
    tester,
  ) async {
    await boot();
    // * Dompet (tunai) jadi minus, Bank (bank) positif
    app.storage.box<Asset>().put(
      app.storage.box<Asset>().get(data.usd.id)!..type = 1,
    );
    addExpense(data.idr, 400000);
    await open(tester, '/asset');
    await tester.tap(find.text('Statistic'));
    await tester.pumpAndSettle();

    final shown = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .where((s) => s.endsWith('%'))
        .map((s) => double.parse(s.substring(0, s.length - 1)));
    expect(shown, isNotEmpty);
    expect(shown.where((v) => v > 100), isEmpty);
    await settleToasts(tester);
  });

  testWidgets('anggaran tanpa kurs: lewat batas tetap terlihat', (
    tester,
  ) async {
    await boot(online: false);
    addExpense(data.idr, 500000);
    await open(tester, '/budget');

    expect(find.textContaining('Over budget by at least'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 1);
    await settleToasts(tester);
  });

  testWidgets('anggaran terkonversi: sisa ditandai perkiraan', (tester) async {
    await boot();
    await open(tester, '/budget');

    expect(
      tester.widget<Text>(find.textContaining('left')).data,
      startsWith('\u2248'),
    );
    await settleToasts(tester);
  });

  // * Emoji tepat di batas potong masing-masing grafik
  for (final (chart, name) in [
    ('Bar', 'Jaja\u{1F354} enak'),
    ('Line', 'Ja\u{1F354}an enak'),
  ]) {
    testWidgets('grafik $chart: nama kategori beremoji tidak crash', (
      tester,
    ) async {
      await boot();
      app.storage.box<Category>().put(data.food..name = name);
      addExpense(data.idr, 5000);
      await open(tester, '/statistic');
      await tester.tap(find.text(chart));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await settleToasts(tester);
    });
  }

  testWidgets('item otomatis muat di 320 px dengan teks 2x', (tester) async {
    await boot();
    final group = AutoTransactionGroup(name: 'G', startDate: DateTime.now());
    app.storage.box<AutoTransactionGroup>().put(group);
    app.storage.box<AutoTransactionItem>().put(
      AutoTransactionItem(
          type: CategoryType.expense.index,
          amountMinor: 12345678900,
          description: 'Langganan internet rumah',
        )
        ..group.target = group
        ..asset.target = data.usd
        ..category.target = data.food,
    );
    await open(
      tester,
      '/auto-transaction/items',
      extra: group,
      size: const Size(320, 700),
      scale: 2,
    );

    expect(tester.takeException(), isNull);
    expect(find.text(r'$ 123,456,789.00'), findsOneWidget);
    await settleToasts(tester);
  });

  // * Halaman pertama 20 baris; sisanya dimuat saat digulir
  for (final (location, card, seed) in [
    (
      '/transaction/search',
      TransactionTile,
      (int i) => addExpense(data.idr, 1000, description: 'cari $i'),
    ),
    (
      '/asset/search',
      AssetCard,
      (int i) {
        app.storage.box<Asset>().put(
          Asset(name: 'cari $i', type: 0, currency: 'idr'),
        );
      },
    ),
    (
      '/budget/search',
      BudgetCard,
      (int i) {
        final category = Category(name: 'cari $i', type: 1);
        app.storage.box<Category>().put(category);
        app.storage.box<Budget>().put(
          Budget(amountLimitMinor: 1000, currency: 'idr')
            ..category.target = category,
        );
      },
    ),
    (
      '/categories/search',
      CategoryCard,
      (int i) {
        app.storage.box<Category>().put(Category(name: 'cari $i', type: 1));
      },
    ),
  ]) {
    testWidgets('$location memuat halaman berikutnya', (tester) async {
      await boot();
      for (var i = 0; i < 30; i++) {
        seed(i);
      }
      await open(tester, location, size: const Size(400, 800));
      await tester.enterText(find.byType(TextField), 'cari');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('cari 0'),
        300,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last,
      );
      expect(find.byType(card), findsWidgets);
      expect(find.text('cari 0'), findsOneWidget);
      // * Keluar dari pencarian menjalankan debounce sekali lagi
      app.router.pop();
      await tester.pumpAndSettle();
      await settleToasts(tester);
    });
  }

  testWidgets('grup dijeda berlabel Paused', (tester) async {
    await boot();
    app.storage.box<AutoTransactionGroup>().put(
      AutoTransactionGroup(name: 'G', startDate: DateTime.now())
        ..isPaused = true
        ..isActive = true,
    );
    await open(tester, '/auto-transaction');

    expect(find.text('Running'), findsNothing);
    expect(find.text('Paused'), findsOneWidget);
    await settleToasts(tester);
  });

  testWidgets('salin banyak menampilkan kategori asal', (tester) async {
    await boot();
    await open(tester, '/transaction/bulk-copy');
    await tester.tap(find.text('Select one or more transactions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nasi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();

    expect(find.text('Original: Makan'), findsOneWidget);
    await settleToasts(tester);
  });

  testWidgets('ubah aset: isian saldo berlabel saldo sekarang', (tester) async {
    await boot();
    await open(
      tester,
      '/asset/edit',
      extra: app.storage.box<Asset>().get(data.usd.id)!..balanceMinor = 1850,
    );

    expect(find.text('Current Balance'), findsOneWidget);
    expect(find.text('Initial Balance'), findsNothing);
    await settleToasts(tester);
  });

  testWidgets('kalender tanpa kurs: hari satu mata uang asing bernominal', (
    tester,
  ) async {
    await boot(online: false);
    app.storage.box<Transaction>().removeAll();
    addExpense(data.usd, 150);
    await open(tester, '/', size: const Size(600, 1400));
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();

    expect(find.text('Mixed'), findsNothing);
    expect(find.text(r'$ 1.5'), findsOneWidget);
    await settleToasts(tester);
  });

  // * Ukuran nyata: ponsel sempit, dan teks sistem diperbesar
  for (final (width, scale) in [(320.0, 1.0), (360.0, 1.3)]) {
    testWidgets('tidak meluber di $width px teks ${scale}x', (tester) async {
      await boot();
      addExpense(data.idr, 5000);
      final overflows = <String>[];
      final report = FlutterError.onError;
      FlutterError.onError = (details) {
        final text = details.toString();
        final file = RegExp(
          r'(transaction_screen|transaction_upsert_screen|'
          r'statistic_chart_view|transaction_filter_sheet)\.dart:\d+',
        ).firstMatch(text)?.group(0);
        if (!text.contains('overflowed')) return report!(details);
        if (file != null) overflows.add(file);
      };
      try {
        await open(
          tester,
          '/',
          size: Size(width, 700),
          scale: scale,
          locale: const Locale('id', 'ID'),
        );
        await tester.tap(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.byIcon(Icons.filter_list),
          ),
        );
        await tester.pumpAndSettle();
        app.router.go('/transaction/add');
        await tester.pumpAndSettle();
        app.router.go('/statistic');
        await tester.pumpAndSettle();
      } finally {
        FlutterError.onError = report;
      }
      expect(overflows, isEmpty);
      await settleToasts(tester);
    });
  }

  testWidgets('tidak meluber di 320 px teks 2x', (tester) async {
    await boot();
    app.storage.box<Category>().put(
      data.food..name = 'Makan dan minum keluarga besar',
    );
    addExpense(data.idr, 1500000000, at: DateTime.now());
    app.storage.box<Budget>().put(
      Budget(
        amountLimitMinor: 5000000,
        currency: 'idr',
        period: BudgetPeriod.custom.index,
        startDate: DateTime(2026, 11, 1),
        endDate: DateTime(2026, 12, 31),
      )..category.target = data.food,
    );
    app.storage.box<AutoTransactionGroup>().put(
      AutoTransactionGroup(name: 'Tagihan rumah', startDate: DateTime.now())
        ..nextExecutedAt = DateTime.now(),
    );
    final overflows = <String>{};
    final report = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = details.toString();
      if (!text.contains('overflowed')) return report!(details);
      final file = RegExp(
        r'(transaction_tile|asset_card|budget_card|app_button|'
        r'auto_group_tile|category_summary_list|monthly_transaction_view|'
        r'calendar_transaction_view)\.dart:\d+',
      ).firstMatch(text)?.group(0);
      if (file != null) overflows.add(file);
    };
    try {
      await open(
        tester,
        '/',
        size: const Size(320, 5000),
        scale: 2,
        locale: const Locale('id', 'ID'),
      );
      for (final tab in [1, 2]) {
        await tester.tap(find.byType(Tab).at(tab));
        await tester.pumpAndSettle();
      }
      for (final location in [
        '/asset',
        '/budget',
        '/auto-transaction',
        '/statistic',
        '/transaction/add',
      ]) {
        app.router.go(location);
        await tester.pumpAndSettle();
      }
    } finally {
      FlutterError.onError = report;
    }
    expect(overflows, isEmpty);
    await settleToasts(tester);
  });
}
