import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/asset/services/asset_balance.dart';

/// Saldo aset seperti yang dilihat aplikasi: saldo awal ditambah transaksi,
/// dalam satuan terkecil
int balanceOf(ObjectBoxStorage storage, Asset asset) {
  final stored = storage.box<Asset>().get(asset.id)!;
  fillBalances(storage.store, [stored]);
  return stored.balanceMinor!;
}
