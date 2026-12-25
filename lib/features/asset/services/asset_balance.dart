import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

/// Pemasukan dikurangi pengeluaran dari transaksi aset yang masih ada
int assetEffectMinor(Store store, int assetId) {
  int sum(CategoryType type) {
    final query = store
        .box<Transaction>()
        .query(
          Transaction_.asset
              .equals(assetId)
              .and(Transaction_.type.equals(type.index))
              .and(Transaction_.deletedAt.isNull()),
        )
        .build();
    final amounts = query.property(Transaction_.amountMinor);
    try {
      return amounts.sum();
    } finally {
      amounts.close();
      query.close();
    }
  }

  return sum(CategoryType.income) - sum(CategoryType.expense);
}

/// Mengisi [Asset.balanceMinor]: saldo awal ditambah pengaruh transaksi
void fillBalances(Store store, Iterable<Asset> assets) {
  store.runInTransaction(TxMode.read, () {
    for (final asset in assets) {
      asset.balanceMinor =
          (asset.openingBalanceMinor ?? 0) + assetEffectMinor(store, asset.id);
    }
  });
}
