import 'package:objectbox/objectbox.dart';
import 'package:ikuyo_finance/core/id/entity_id.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';

@Entity()
class AutoTransactionItem {
  @Id()
  int id;

  @Unique()
  String ulid;

  // * Bisa disable 1 item tanpa hapus grup
  bool isActive;

  // * Urutan tampil dalam grup
  int sortOrder;

  /// Hanya data lama: transaksi asal sebelum item menyimpan isinya sendiri.
  /// Dibaca migrasi dan impor backup lama saja
  final transaction = ToOne<Transaction>();
  final group = ToOne<AutoTransactionGroup>();

  // * Isi yang dibukukan setiap jadwal
  final asset = ToOne<Asset>();
  final category = ToOne<Category>();
  int? type; // * Index CategoryType
  int? amountMinor;
  String? description;

  @Property(type: PropertyType.date)
  DateTime createdAt;

  @Property(type: PropertyType.date)
  DateTime updatedAt;

  @Property(type: PropertyType.date)
  DateTime? deletedAt;

  /// Transaksi asal yang masih ada, untuk konversi data lama
  Transaction? get legacyTemplate {
    final target = transaction.target;
    return target?.deletedAt == null ? target : null;
  }

  /// Cukup untuk dibukukan
  bool get isComplete =>
      type != null &&
      amountMinor != null &&
      asset.target != null &&
      asset.target!.deletedAt == null;

  /// Aktif, lengkap, dan kategorinya belum dihapus
  bool get isBookable =>
      isActive && isComplete && category.target?.deletedAt == null;

  void copyTemplate(Transaction? template) {
    asset.targetId = template?.asset.targetId ?? 0;
    category.targetId = template?.category.targetId ?? 0;
    type = template?.direction.index;
    amountMinor = template?.amountMinor;
    description = template?.description;
  }

  AutoTransactionItem({
    this.id = 0,
    String? ulid,
    this.isActive = true,
    this.sortOrder = 0,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.deletedAt,
    this.type,
    this.amountMinor,
    this.description,
  }) : ulid = ulid ?? newEntityId(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();
}
