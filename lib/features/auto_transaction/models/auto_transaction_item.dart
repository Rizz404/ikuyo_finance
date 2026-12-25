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

  // * Template transaksi — amount, asset, category, description dibaca dari sini saat eksekusi
  final transaction = ToOne<Transaction>();

  final group = ToOne<AutoTransactionGroup>();

  // * Kolom tahap 4: isi template milik item sendiri, menggantikan [transaction]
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

  /// Template yang masih ada; null kalau transaksinya sudah dihapus
  Transaction? get template {
    final target = transaction.target;
    return target?.deletedAt == null ? target : null;
  }

  void copyTemplate(Transaction? template) {
    asset.targetId = template?.asset.targetId ?? 0;
    category.targetId = template?.category.targetId ?? 0;
    type = template?.type;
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
