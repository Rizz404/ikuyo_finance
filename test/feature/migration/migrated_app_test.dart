// "Aplikasi berjalan penuh di atas data hasil migrasi semua set" (bagian 6).
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_converter.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/asset/models/get_assets_params.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/migration_fixtures.dart';
import '../../support/migration_harness.dart';
import '../../support/test_app.dart';
import '../../support/test_logger.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(bootstrapTestLogger);

  const routes = [
    '/transaction',
    '/statistic',
    '/asset',
    '/other',
    '/data-check',
    '/auto-transaction',
    '/orphan-transactions',
    '/missed-schedules',
    '/export',
  ];

  for (final fixture in migrationFixtures()) {
    testWidgets(
      '${fixture.name}: semua layar dan saldo',
      (tester) async {
        final currency = currencyOf(fixture);
        SharedPreferences.setMockInitialValues({
          StorageKeys.currency: currency.name,
          'cached_exchange_rates': '{"usd":1.0,"idr":16800.0}',
          'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
        });
        rootBundle.clear();
        late Install install;
        late TestApp app;
        await tester.runAsync(() async {
          install = Install.fromFixture(fixture);
          await install.migrate(preference: currency.name, currency: currency);
          app = await TestApp.boot(directory: install.database);
        });
        addTearDown(() {
          app.close();
          install.delete();
        });

        final digits = Currency.getByCode(currency).decimalDigits;
        final scale = pow(10, digits);
        final expected = {
          for (final a in fixture.expected['assets'] as List)
            (a['ulid'] as String).toUpperCase(): ((a['balance'] as num) * scale)
                .round(),
        };
        final listed =
            (await app.assetRepository
                    .getAssets(const GetAssetsParams(limit: 100000))
                    .run())
                .getOrElse((f) => throw Exception(f.message))
                .data!;
        expect(
          {for (final a in listed) a.ulid: a.balanceMinor},
          {
            for (final a in app.storage.box<Asset>().getAll())
              if (a.deletedAt == null) a.ulid: expected[a.ulid],
          },
        );

        await tester.pumpWidget(app.build());
        await tester.pumpAndSettle();
        for (final route in routes) {
          app.router.go(route);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: route);
        }

        app.router.go('/asset');
        await tester.pumpAndSettle();
        if (listed.isNotEmpty) {
          final first = listed.first;
          final text = CurrencyConverter.format(
            amount: minorToAmount(first.balanceMinor!, digits),
            currency: Currency.getByCode(currency),
          );
          expect(find.text(text), findsWidgets, reason: 'saldo di daftar aset');
        }
        if (app.storage.box<Budget>().count() > 0) {
          app.router.go('/statistic');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        expect(find.byType(ErrorWidget), findsNothing);
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
      },
      timeout: const Timeout(Duration(minutes: 5)),
    );
  }
}
