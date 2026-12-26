import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/money.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';

/// Kurs dari https://open.er-api.com. Yang disimpan hanya hasil pengambilan
/// yang berhasil; kalau belum pernah berhasil, tidak ada kurs
class ExchangeRateService {
  final Dio _dio;
  final SharedPreferences _prefs;

  static const _baseUrl = 'https://open.er-api.com/v6/latest/USD';
  static const _cacheKey = 'cached_exchange_rates';
  static const _cacheTimestampKey = 'exchange_rates_timestamp';

  static const _cacheDuration = Duration(hours: 12);

  ExchangeRateService(this._prefs, {Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 10),
            ),
          );

  /// Kurs terakhir yang berhasil diambil
  ExchangeRates? cached() {
    final json = _prefs.getString(_cacheKey);
    final timestamp = _prefs.getInt(_cacheTimestampKey);
    if (json == null || timestamp == null) return null;
    try {
      final codes = CurrencyCode.values.asNameMap();
      final rates = <CurrencyCode, double>{
        for (final entry in (jsonDecode(json) as Map<String, dynamic>).entries)
          if (codes[entry.key] != null)
            codes[entry.key]!: (entry.value as num).toDouble(),
      };
      return ExchangeRates(
        perUsd: rates,
        fetchedAt: DateTime.fromMillisecondsSinceEpoch(timestamp),
      );
    } catch (_) {
      return null;
    }
  }

  /// Mengambil kurs baru kalau yang tersimpan sudah lewat 12 jam. Gagal
  /// berarti kurs lama tetap dipakai, atau null
  Future<ExchangeRates?> refresh() async {
    final stored = cached();
    if (stored != null) {
      final age = DateTime.now().difference(stored.fetchedAt);
      // * Tanggal masa depan berarti jam perangkat pernah salah
      if (!age.isNegative && age <= _cacheDuration) return stored;
    }
    try {
      final response = await _dio.get<Map<String, dynamic>>(_baseUrl);
      final api = response.data!['rates'] as Map<String, dynamic>;
      final rates = {
        for (final code in CurrencyCode.values)
          if (api[code.name.toUpperCase()] != null)
            code.name: (api[code.name.toUpperCase()] as num).toDouble(),
      };
      if (rates.isEmpty) return stored;
      await _prefs.setString(_cacheKey, jsonEncode(rates));
      await _prefs.setInt(
        _cacheTimestampKey,
        DateTime.now().millisecondsSinceEpoch,
      );
      return cached();
    } catch (e) {
      talker.warning('Kurs gagal diambil: ${e.runtimeType}');
      return stored;
    }
  }
}
