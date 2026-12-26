import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/currency/models/currency_marker.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/core/storage/query_extensions.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/core/storage/data_version.dart';
import 'package:ikuyo_finance/features/asset/services/asset_history.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

/// Service to handle currency migration across all financial data
class CurrencyMigrationService {
  final ObjectBoxStorage _storage;

  const CurrencyMigrationService(this._storage);

  /// Mata uang tempat nominal di database disimpan, atau null untuk
  /// instalasi lama yang belum memiliki penanda.
  CurrencyCode? readMarker() {
    final marker = _storage.box<CurrencyMarker>().getAll().firstOrNull;
    if (marker == null) return null;
    for (final code in CurrencyCode.values) {
      if (code.name == marker.currency) return code;
    }
    return null;
  }

  /// Menentukan mata uang aktif saat startup. Penanda DB menang; instalasi
  /// lama tanpa penanda mengadopsi [preferred] (nilai prefs) tanpa
  /// mengubah nominal apa pun.
  CurrencyCode resolveStoredCurrency(CurrencyCode preferred) {
    return _storage.store.runInTransaction(TxMode.write, () {
      final stored = readMarker();
      if (stored != null) return stored;
      _writeMarker(preferred);
      return preferred;
    });
  }

  /// Menandai ulang mata uang tanpa mengonversi nominal (display-only).
  void markStoredCurrency(CurrencyCode code) {
    _storage.store.runInTransaction(TxMode.write, () => _writeMarker(code));
  }

  void _writeMarker(CurrencyCode code) {
    final box = _storage.box<CurrencyMarker>();
    final existing = box.getAll();
    final marker = existing.isEmpty
        ? CurrencyMarker(currency: code.name)
        : (existing.first
            ..currency = code.name
            ..updatedAt = DateTime.now());
    if (existing.length > 1) {
      box.removeMany(existing.skip(1).map((m) => m.id).toList());
    }
    box.put(marker);
  }

  /// Mengganti mata uang utama. Nominal, aset, dan anggaran tidak diubah
  void changeCurrency(CurrencyCode code) =>
      _storage.store.runInTransaction(TxMode.write, () {
        // * Mata uang data lama dikunci dulu, supaya tidak ikut berganti
        final version = _storage.box<DataVersion>().getAll().firstOrNull;
        final old = readMarker();
        if (version != null && version.legacyCurrency == null && old != null) {
          version.legacyCurrency = old.name;
          _storage.box<DataVersion>().put(version);
        }
        _writeMarker(code);
      });

  CurrencyCode? readLegacyCurrency() {
    final version = _storage.box<DataVersion>().getAll().firstOrNull;
    return CurrencyCode.values.asNameMap()[version?.legacyCurrency];
  }

  /// Apakah ada nominal dalam mata uang selain yang utama. Aset kosong tanpa
  /// riwayat tidak dihitung
  bool hasOtherCurrencies() {
    final main = readMarker()?.name;
    if (main == null) return false;
    return _storage
            .box<Asset>()
            .query(Asset_.deletedAt.isNull())
            .findAndClose()
            .any(
              (a) =>
                  a.currency != main &&
                  ((a.openingBalanceMinor ?? 0) != 0 ||
                      assetHasHistory(_storage.store, a.id)),
            ) ||
        _storage.box<Budget>().getAll().any(
          (b) => b.deletedAt == null && (b.currency ?? main) != main,
        ) ||
        _hasLegacyTransactions(main);
  }

  // * Transaksi tanpa aset bermata uang data lama
  bool _hasLegacyTransactions(String main) =>
      (readLegacyCurrency()?.name ?? main) != main &&
      _storage
              .box<Transaction>()
              .query(
                Transaction_.asset
                    .equals(0)
                    .and(Transaction_.deletedAt.isNull()),
              )
              .countAndClose() >
          0;

  /// Aset tanpa riwayat dan bersaldo nol yang belum memakai [code]
  List<Asset> emptyAssetsNotIn(CurrencyCode code) => [
    for (final asset
        in _storage
            .box<Asset>()
            .query(Asset_.deletedAt.isNull())
            .findAndClose())
      if (asset.currency != code.name &&
          (asset.openingBalanceMinor ?? 0) == 0 &&
          !assetHasHistory(_storage.store, asset.id))
        asset,
  ];

  /// Hanya atas persetujuan pengguna
  void useCurrencyForEmptyAssets(CurrencyCode code) =>
      _storage.store.runInTransaction(TxMode.write, () {
        final now = DateTime.now();
        _storage.box<Asset>().putMany([
          for (final asset in emptyAssetsNotIn(code))
            asset
              ..currency = code.name
              ..updatedAt = now,
        ]);
      });
}
