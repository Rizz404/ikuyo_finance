import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/currency/models/currency_marker.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/core/storage/query_extensions.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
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

  /// Apakah sudah ada nominal yang artinya akan berubah kalau mata uangnya
  /// diganti. Data terhapus tidak dihitung karena tidak pernah ditampilkan.
  bool hasAmounts() =>
      _storage
              .box<Transaction>()
              .query(Transaction_.deletedAt.isNull())
              .countAndClose() >
          0 ||
      _storage.box<Budget>().query(Budget_.deletedAt.isNull()).countAndClose() >
          0 ||
      _storage
          .box<Asset>()
          .query(Asset_.deletedAt.isNull())
          .findAndClose()
          .any((a) => (a.openingBalanceMinor ?? 0) != 0) ||
      _storage
          .box<AutoTransactionItem>()
          .query(AutoTransactionItem_.deletedAt.isNull())
          .findAndClose()
          .any((i) => (i.amountMinor ?? 0) != 0);

  /// Mengganti mata uang selama belum ada nominal; false kalau sudah ada.
  /// Mata uang utama untuk data campuran menyusul di bagian 8
  bool changeCurrency(CurrencyCode code) =>
      _storage.store.runInTransaction(TxMode.write, () {
        if (hasAmounts()) return false;
        _writeMarker(code);
        final assets = _storage.box<Asset>();
        assets.putMany([
          for (final a in assets.getAll()) a..currency = code.name,
        ]);
        final budgets = _storage.box<Budget>();
        budgets.putMany([
          for (final b in budgets.getAll()) b..currency = code.name,
        ]);
        return true;
      });
}
