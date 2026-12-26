// Regression: R03 (currency preference is written outside the ObjectBox
// transaction; a prefs failure or restart must not let the preference override
// the DB marker). Real ObjectBox store, real CurrencyCubit and
// CurrencyMigrationService. Only the platform preference store is faked so its
// write can fail like a disk/OS error.
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/objectbox_test_store.dart';
import '../support/test_logger.dart';

class _Prefs implements SharedPreferences {
  final Map<String, Object> values;
  bool failWrites = false;
  _Prefs(this.values);

  @override
  String? getString(String key) => values[key] as String?;

  @override
  Future<bool> setString(String key, String value) async {
    if (failWrites) throw StateError('simulated preference write failure');
    values[key] = value;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _OfflineRates implements ExchangeRateService {
  @override
  Future<ExchangeRates?> refresh() async => null;

  @override
  ExchangeRates? cached() => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(bootstrapTestLogger);

  late ObjectBoxTestStore store;
  setUp(() async => store = await ObjectBoxTestStore.open());
  tearDown(() => store.close());

  CurrencyCubit cubitFor(SharedPreferences prefs) => CurrencyCubit(
    prefs,
    CurrencyMigrationService(store.storage),
    _OfflineRates(),
  );

  test('a preference write failure after a committed change does not let a '
      'restart revert it', () async {
    final prefs = _Prefs({StorageKeys.currency: 'idr'})..failWrites = true;

    final cubit = cubitFor(prefs);
    expect(await cubit.setCurrency(CurrencyCode.usd), isTrue);
    await cubit.close();

    // * Restart: prefs masih "idr" karena tulisannya gagal
    final restarted = cubitFor(prefs);
    expect(restarted.state.currentCurrency, CurrencyCode.usd);
    await restarted.close();

    // * Begitu prefs pulih, startup menyelaraskannya dari penanda DB
    prefs.failWrites = false;
    final healed = cubitFor(prefs);
    await pumpEventQueue();
    expect(prefs.getString(StorageKeys.currency), 'usd');
    await healed.close();
  });

  test(
    'legacy install without a DB marker adopts the stored preference',
    () async {
      final prefs = _Prefs({StorageKeys.currency: 'usd'});

      final cubit = cubitFor(prefs);
      expect(cubit.state.currentCurrency, CurrencyCode.usd);
      expect(
        CurrencyMigrationService(store.storage).readMarker(),
        CurrencyCode.usd,
      );
      await cubit.close();
    },
  );

  test('a change with amounts keeps them and the preference follows the '
      'marker', () async {
    final prefs = _Prefs({StorageKeys.currency: 'idr'});
    final cubit = cubitFor(prefs);
    store.storage.box<Transaction>().put(Transaction(amountMinor: 168000));

    expect(await cubit.setCurrency(CurrencyCode.usd), isTrue);

    expect(cubit.state.currentCurrency, CurrencyCode.usd);
    expect(prefs.getString(StorageKeys.currency), 'usd');
    expect(
      store.storage.box<Transaction>().getAll().single.amountMinor,
      168000,
    );
    await cubit.close();
  });
}
