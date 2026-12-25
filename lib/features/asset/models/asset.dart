import 'package:objectbox/objectbox.dart';
import 'package:ikuyo_finance/core/id/entity_id.dart';

enum AssetType { cash, bank, eWallet, stock, crypto }

@Entity()
class Asset {
  @Id()
  int id;

  @Unique()
  String ulid;

  String name;
  int type; // * Stored as int, mapped to AssetType enum
  double balance;
  String? icon;

  // * Kolom tahap 4; kosong sampai migrasi data. `balance` lama dibekukan
  int? openingBalanceMinor;
  String? currency;

  @Property(type: PropertyType.date)
  DateTime createdAt;

  @Property(type: PropertyType.date)
  DateTime updatedAt;

  @Property(type: PropertyType.date)
  DateTime? deletedAt;

  /// Saldo terhitung, diisi repository; tidak disimpan
  @Transient()
  int? balanceMinor;

  Asset({
    this.id = 0,
    String? ulid,
    required this.name,
    required this.type,
    this.balance = 0,
    this.icon,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.deletedAt,
    this.openingBalanceMinor,
    this.currency,
  }) : ulid = ulid ?? newEntityId(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  // * Helper getters/setters untuk type enum
  AssetType get assetType => AssetType.values[type];
  set assetType(AssetType value) => type = value.index;
}
