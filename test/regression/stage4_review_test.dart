// Temuan review bagian 6: mata uang basi setelah impor, saldo basi saat aset
// disimpan, dan nominal di pesan galat.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/cubit/currency_cubit.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/asset/models/create_asset_params.dart';
import 'package:ikuyo_finance/features/backup/bloc/backup_bloc.dart';
import 'package:ikuyo_finance/features/backup/models/backup_v3.dart';
import 'package:ikuyo_finance/features/transaction/models/create_transaction_params.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/money.dart';
import '../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('galat konversi tidak memuat nominalnya', () {
    expect(
      () => amountToMinor(123456789012345678.0, 2),
      throwsA(
        isA<ArgumentError>().having(
          (e) => '$e',
          'pesan',
          isNot(contains('12345')),
        ),
      ),
    );
  });

  group('aplikasi', () {
    late TestApp app;

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'cached_exchange_rates': '{"usd":1.0,"idr":16800.0}',
        'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
      });
      rootBundle.clear();
      app = await TestApp.boot();
    });
    tearDown(() => app.close());

    testWidgets('impor mata uang lain diikuti juga di luar layar backup', (
      tester,
    ) async {
      await tester.pumpWidget(app.build());
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(Scaffold).first);
      final bloc = context.read<BackupBloc>();
      final currency = context.read<CurrencyCubit>();
      expect(currency.state.currentCurrency, CurrencyCode.idr);

      var imported = false;
      final sub = bloc.stream.listen(
        (s) => imported |= s.status == BackupStatus.success && s.isImport,
      );
      addTearDown(sub.cancel);
      bloc.add(
        BackupImportRequested(
          BackupV3(
            createdAt: DateTime(2026),
            currency: CurrencyCode.usd,
            data: {for (final table in BackupV3.tables) table: []},
          ),
        ),
      );
      // * Worker impor memakai waktu nyata, bloc memakai waktu test
      for (var i = 0; i < 100 && !imported; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      expect(imported, isTrue);
      await tester.pumpAndSettle();

      expect(currency.state.currentCurrency, CurrencyCode.usd);
    });

    testWidgets('menyimpan aset tanpa mengubah saldo tidak menimpanya', (
      tester,
    ) async {
      final asset =
          (await app.assetRepository
                  .createAsset(
                    const CreateAssetParams(
                      name: 'Wallet',
                      type: AssetType.cash,
                      balance: 100000,
                    ),
                  )
                  .run())
              .getOrElse((f) => throw Exception(f.message))
              .data!;
      await tester.pumpWidget(app.build());
      await tester.pumpAndSettle();
      app.router.push('/asset/edit', extra: asset);
      await tester.pumpAndSettle();

      // * Seperti jadwal yang jatuh tempo selama formulir terbuka
      await app.transactionRepository
          .createTransaction(
            CreateTransactionParams(
              assetUlid: asset.ulid,
              type: CategoryType.expense,
              amount: 40000,
            ),
          )
          .run();
      final save = find.text('Save Changes').first;
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(balanceOf(app.storage, asset), 60000);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    });
  });
}
