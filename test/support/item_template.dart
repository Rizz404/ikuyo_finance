import 'package:ikuyo_finance/features/auto_transaction/models/auto_item_template.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';

/// Isi item yang disalin dari [t], seperti "salin dari transaksi"
AutoItemTemplate templateOf(Transaction t) => AutoItemTemplate(
  assetUlid: t.asset.target!.ulid,
  categoryUlid: t.category.target?.ulid,
  type: t.direction,
  amountMinor: t.amountMinor!,
  description: t.description,
);
