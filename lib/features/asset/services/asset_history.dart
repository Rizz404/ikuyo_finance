import 'package:ikuyo_finance/core/storage/query_extensions.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

/// Apakah ada transaksi atau item otomatis yang menunjuk aset ini, termasuk
/// yang sudah dihapus. Aturan sama dengan `AssetHasHistory` di server: kalau
/// benar, mata uang asetnya terkunci
bool assetHasHistory(Store store, int assetId) =>
    store
            .box<Transaction>()
            .query(Transaction_.asset.equals(assetId))
            .countAndClose() >
        0 ||
    store
            .box<AutoTransactionItem>()
            .query(AutoTransactionItem_.asset.equals(assetId))
            .countAndClose() >
        0;
