import 'package:ikuyo_finance/core/currency/models/currency.dart';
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

  /// Mata uang yang dilihat pengguna saat mengisi nominal
  final CurrencyCode? currency;

  const AutoItemTemplate({
    required this.assetUlid,
    this.categoryUlid,
    required this.type,
    required this.amountMinor,
    this.description,
    this.currency,
  });
}
