import 'package:ikuyo_finance/core/storage/query_extensions.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

/// Melepas item dari transaksi asalnya (data dari sebelum item punya isi
/// sendiri). Isinya disalin sekali lagi, karena sampai saat itu transaksi
/// itulah yang dibukukan; kalau sudah dihapus, itemnya dinonaktifkan.
void detachItemTemplates(Store store) =>
    store.runInTransaction(TxMode.write, () {
      final box = store.box<AutoTransactionItem>();
      final items = box
          .query(AutoTransactionItem_.transaction.notEquals(0))
          .findAndClose();
      for (final item in items) {
        final source = item.legacyTemplate;
        if (source == null) {
          item.isActive = false;
        } else {
          item.copyTemplate(source);
        }
        item.transaction.targetId = 0;
      }
      box.putMany(items);
    });
