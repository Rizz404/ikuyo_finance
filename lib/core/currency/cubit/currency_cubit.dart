import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/service/currency_migration_service.dart';
import 'package:ikuyo_finance/core/currency/service/exchange_rate_service.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_converter.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';

part 'currency_state.dart';

class CurrencyCubit extends Cubit<CurrencyState> {
  final SharedPreferences _prefs;
  final CurrencyMigrationService _migrationService;
  final ExchangeRateService _exchangeRateService;

  CurrencyCubit(this._prefs, this._migrationService, this._exchangeRateService)
    : super(
        CurrencyState(
          currentCurrency: _loadCurrency(_prefs, _migrationService),
        ),
      ) {
    logInfo('CurrencyCubit initialized with ${state.currentCurrency}');
    _syncPreference(state.currentCurrency);
    // * Fetch live exchange rates on init
    refreshExchangeRates();
  }

  static CurrencyCode _loadCurrency(
    SharedPreferences prefs,
    CurrencyMigrationService migrationService,
  ) {
    final currencyName = prefs.getString(StorageKeys.currency);
    final preferred = CurrencyCode.values.firstWhere(
      (c) => c.name == currencyName,
      orElse: () => CurrencyCode.idr,
    );
    // * Penanda DB adalah sumber kebenaran; prefs hanya cermin
    try {
      return migrationService.resolveStoredCurrency(preferred);
    } catch (e, s) {
      talker.error('[CurrencyCubit] Failed to read currency marker', e, s);
      return preferred;
    }
  }

  /// Selaraskan prefs dengan penanda DB; kegagalan tidak fatal karena
  /// penanda tetap menjadi sumber kebenaran pada startup berikutnya.
  Future<bool> _syncPreference(CurrencyCode code) async {
    try {
      if (_prefs.getString(StorageKeys.currency) == code.name) return true;
      await _prefs.setString(StorageKeys.currency, code.name);
      return true;
    } catch (e, s) {
      logError('Failed to persist currency preference', e, s);
      return false;
    }
  }

  /// Mengganti mata uang; false kalau sudah ada nominal (tidak ada konversi)
  Future<bool> setCurrency(CurrencyCode code) async {
    if (code == state.currentCurrency) return true;
    try {
      if (!_migrationService.changeCurrency(code)) return false;
      // * Penanda sudah commit; prefs hanya cermin
      await _syncPreference(code);
      if (!isClosed) emit(state.copyWith(currentCurrency: code));
      return true;
    } catch (e, s) {
      logError('Failed to change currency', e, s);
      return false;
    }
  }

  /// Muat ulang mata uang dari penanda DB (mis. setelah impor backup
  /// commit), lalu selaraskan prefs sebagai cermin
  Future<void> reloadFromStore() async {
    try {
      final code = _migrationService.readMarker();
      if (code == null) return;
      await _syncPreference(code);
      if (isClosed || code == state.currentCurrency) return;
      emit(state.copyWith(currentCurrency: code));
      logInfo('Currency reloaded from store: ${code.name}');
    } catch (e, s) {
      logError('Failed to reload currency from store', e, s);
    }
  }

  /// Format amount in current currency (no conversion needed now)
  String formatAmount(double amount, {bool compact = false}) {
    return CurrencyConverter.format(
      amount: amount,
      currency: state.currency,
      compact: compact,
    );
  }

  /// Get current currency symbol
  String get symbol => state.currency.symbol;

  /// Get all available currencies
  List<Currency> get availableCurrencies => Currency.currencies.values.toList();

  /// Fetch live exchange rates from API and update Currency model
  Future<void> refreshExchangeRates() async {
    try {
      emit(state.copyWith(isLoadingRates: true));
      final rates = await _exchangeRateService.fetchRates();
      Currency.updateRates(rates);
      if (isClosed) return;
      emit(
        state.copyWith(isLoadingRates: false, ratesLastUpdated: DateTime.now()),
      );
      logInfo('Exchange rates refreshed successfully');
    } catch (e, s) {
      logError('Failed to refresh exchange rates', e, s);
      if (isClosed) return;
      emit(state.copyWith(isLoadingRates: false));
    }
  }
}
