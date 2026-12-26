import 'package:ikuyo_finance/core/currency/utils/currency_book.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

/// Perbaikan data yang menyangkut saldo, masing-masing dalam satu write
/// transaction. Data terhapus tidak disentuh.
class DataFixes {
  final Store store;

  const DataFixes(this.store);

  List<Transaction> _transactions(Iterable<String> ulids) {
    final wanted = ulids.toSet();
    final query = store
        .box<Transaction>()
        .query(
          Transaction_.ulid
              .oneOf(wanted.toList())
              .and(Transaction_.deletedAt.isNull()),
        )
        .build();
    try {
      return query.find();
    } finally {
      query.close();
    }
  }

  void _write(void Function() action) =>
      store.runInTransaction(TxMode.write, action);

  void _save(List<Transaction> rows) {
    final now = DateTime.now();
    for (final row in rows) {
      row.updatedAt = now;
    }
    store.box<Transaction>().putMany(rows);
  }

  /// Pemasukan tanpa kategori yang memang pemasukan; tidak ditanyakan lagi
  void confirmIncome(String ulid) => _write(() {
    final rows = _transactions([ulid]);
    for (final row in rows) {
      row.incomeConfirmed = true;
    }
    _save(rows);
  });

  /// Pemasukan yang sebenarnya pengeluaran. [keepBalance] menyesuaikan saldo
  /// awal; tanpa itu saldo aset berkurang dua kali nominal.
  void convertToExpense(String ulid, {required bool keepBalance}) => _write(() {
    final rows = _transactions([
      ulid,
    ]).where((t) => t.direction == CategoryType.income).toList();
    for (final row in rows) {
      row.type = CategoryType.expense.index;
      final asset = row.asset.target;
      if (keepBalance && asset != null) {
        asset.openingBalanceMinor =
            asset.openingBalanceMinor! + 2 * row.amountMinor!;
        asset.updatedAt = DateTime.now();
        store.box<Asset>().put(asset);
      }
    }
    _save(rows);
  });

  /// Memindahkan transaksi tanpa aset; saldo aset tujuan tetap
  void moveToAsset(Iterable<String> ulids, String assetUlid) => _write(() {
    final query = store
        .box<Asset>()
        .query(Asset_.ulid.equals(assetUlid).and(Asset_.deletedAt.isNull()))
        .build();
    final asset = query.findFirst();
    query.close();
    if (asset == null) throw StateError('aset tujuan tidak ada');

    final rows = _transactions(
      ulids,
    ).where((t) => t.asset.target == null).toList();
    // * Tanpa konversi: angkanya milik mata uang data lama
    final book = CurrencyBook.read(store);
    if (rows.isNotEmpty && book.of(asset) != book.legacy) {
      throw StateError('mata uang aset tujuan berbeda');
    }
    var effect = 0;
    for (final row in rows) {
      effect += row.isExpense ? -row.amountMinor! : row.amountMinor!;
      row.asset.target = asset;
    }
    asset.openingBalanceMinor = asset.openingBalanceMinor! - effect;
    asset.updatedAt = DateTime.now();
    store.box<Asset>().put(asset);
    _save(rows);
  });

  /// Menghapus transaksi tanpa aset (penanda hapus)
  void deleteOrphans(Iterable<String> ulids) => _write(() {
    final rows = _transactions(
      ulids,
    ).where((t) => t.asset.target == null).toList();
    final now = DateTime.now();
    for (final row in rows) {
      row.deletedAt = now;
    }
    _save(rows);
  });
}
