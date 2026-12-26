import 'package:ikuyo_finance/features/category/models/category.dart';

/// Isi yang dibukukan sebuah item otomatis, berdiri sendiri dari transaksi mana
/// pun
class AutoItemTemplate {
  final String assetUlid;
  final String? categoryUlid;
  final CategoryType type;

  /// Satuan terkecil mata uang
  final int amountMinor;
  final String? description;

  const AutoItemTemplate({
    required this.assetUlid,
    this.categoryUlid,
    required this.type,
    required this.amountMinor,
    this.description,
  });
}
