// Kurs tidak ada, kurs lama, dan mata uang utama diganti berkali-kali.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/mixed_currencies.dart';
import '../../support/objectbox_test_store.dart';
import '../../support/test_logger.dart';

/// Batas jaringan: menjawab [body], atau gagal kalau null
class _Api implements HttpClientAdapter {
  Map<String, Object>? body;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    final reply = body;
    if (reply == null) {
      throw DioException(requestOptions: options, error: 'offline');
    }
    return ResponseBody.fromString(
      jsonEncode(reply),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUpAll(bootstrapTestLogger);

  late SharedPreferences prefs;
  late _Api api;
  late ExchangeRateService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    api = _Api();
    service = ExchangeRateService(prefs, dio: Dio()..httpClientAdapter = api);
  });

  test('belum pernah berhasil: tidak ada kurs, juga bukan bawaan', () async {
    expect(await service.refresh(), isNull);
    expect(service.cached(), isNull);
    expect(api.calls, 1);
  });

  test('yang berhasil disimpan beserta waktunya', () async {
    api.body = {
      'rates': {'USD': 1, 'IDR': 16000, 'XXX': 5},
    };
    final before = DateTime.now().subtract(const Duration(seconds: 1));

    final rates = (await service.refresh())!;

    expect(rates.perUsd, {CurrencyCode.usd: 1.0, CurrencyCode.idr: 16000.0});
    expect(rates.fetchedAt.isAfter(before), isTrue);
    // * Masih segar: tidak mengambil lagi
    await service.refresh();
    expect(api.calls, 1);
  });

  test(
    'kurs lama dipakai kalau pengambilan gagal, dengan tanggalnya',
    () async {
      final old = DateTime(2026, 11, 1, 8);
      await prefs.setString('cached_exchange_rates', '{"usd":1,"idr":15000}');
      await prefs.setInt(
        'exchange_rates_timestamp',
        old.millisecondsSinceEpoch,
      );

      final rates = (await service.refresh())!;

      expect(api.calls, 1);
      expect(rates.fetchedAt, old);
      expect(rates.convert(1, CurrencyCode.usd, CurrencyCode.idr), 15000);
    },
  );

  test('kurs bertanggal masa depan dianggap basi', () async {
    api.body = {
      'rates': {'USD': 1, 'IDR': 16000},
    };
    await prefs.setString('cached_exchange_rates', '{"usd":1,"idr":1}');
    await prefs.setInt(
      'exchange_rates_timestamp',
      DateTime.now().add(const Duration(days: 365)).millisecondsSinceEpoch,
    );

    final rates = (await service.refresh())!;

    expect(api.calls, 1);
    expect(rates.convert(1, CurrencyCode.usd, CurrencyCode.idr), 16000);
    expect(rates.fetchedAt.isAfter(DateTime.now()), isFalse);
  });

  test('mata uang tanpa kurs tidak dikonversi', () {
    expect(testRates().convert(1, CurrencyCode.eur, CurrencyCode.idr), isNull);
    expect(testRates().convert(5, CurrencyCode.eur, CurrencyCode.eur), 5);
  });

  test('mata uang utama diganti berkali-kali tidak mengubah apa pun', () async {
    final store = await ObjectBoxTestStore.open();
    addTearDown(store.close);
    MixedData(store.storage);
    List<Object?> snapshot() => [
      for (final a in store.storage.box<Asset>().getAll())
        (a.currency, a.openingBalanceMinor),
      for (final t in store.storage.box<Transaction>().getAll()) t.amountMinor,
      for (final b in store.storage.box<Budget>().getAll())
        (b.currency, b.amountLimitMinor),
    ];
    final before = snapshot();
    await prefs.setString(StorageKeys.currency, 'idr');
    final cubit = CurrencyCubit(
      prefs,
      CurrencyMigrationService(store.storage),
      service,
    );
    addTearDown(cubit.close);

    for (var round = 0; round < 3; round++) {
      for (final code in CurrencyCode.values) {
        expect(await cubit.setCurrency(code), isTrue);
        expect(cubit.state.currentCurrency, code);
      }
    }

    expect(snapshot(), before);
    expect(
      prefs.getString(StorageKeys.currency),
      CurrencyCode.values.last.name,
    );
  });
}
