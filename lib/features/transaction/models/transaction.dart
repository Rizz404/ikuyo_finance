import 'package:objectbox/objectbox.dart';
import 'package:ikuyo_finance/core/id/entity_id.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';

@Entity()
class Transaction {
  @Id()
  int id;

  @Unique()
  String ulid;

  // * Relasi ke Asset (required)
  final asset = ToOne<Asset>();

  // * Relasi ke Category (optional)
  final category = ToOne<Category>();

  double amount;

  // * Arah transaksi eksplisit (index CategoryType), null = data lama
  // * yang belum dimigrasi
  int? type;

  @Property(type: PropertyType.date)
  DateTime? transactionDate;

  String? description;
  String? imagePath;

  // * Kolom tahap 4; kosong sampai migrasi data. `amount` lama dibekukan
  int? amountMinor;

  /// Tanggal kalender saat dicatat, `YYYY-MM-DD`
  String? occurredOn;

  /// Koreksi saldo: memengaruhi saldo, tidak masuk statistik
  bool? isAdjustment;

  /// ID item otomatis asal, bersama [scheduledFor] (`YYYY-MM-DDTHH:MM`)
  String? recurringItemUlid;
  String? scheduledFor;

  /// Pemasukan tanpa kategori yang sudah dipastikan pengguna
  bool? incomeConfirmed;

  @Property(type: PropertyType.date)
  DateTime createdAt;

  @Property(type: PropertyType.date)
  DateTime updatedAt;

  @Property(type: PropertyType.date)
  DateTime? deletedAt;

  Transaction({
    this.id = 0,
    String? ulid,
    this.amount = 0,
    this.type,
    this.transactionDate,
    this.description,
    this.imagePath,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.deletedAt,
    this.amountMinor,
    this.occurredOn,
    this.isAdjustment,
    this.recurringItemUlid,
    this.scheduledFor,
    this.incomeConfirmed,
  }) : ulid = ulid ?? newEntityId(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  /// Arah transaksi efektif untuk saldo, statistik, ekspor, dan scheduler
  /// * Prioritas tunggal: type tersimpan → tipe kategori → income
  /// * Baris lama tanpa kategori dibukukan sebagai income sebelum A04;
  ///   backfill mengisi type = income agar saldo historis tidak berubah
  @Transient()
  CategoryType get direction {
    final stored = type;
    if (stored != null && stored >= 0 && stored < CategoryType.values.length) {
      return CategoryType.values[stored];
    }
    return category.target?.categoryType ?? CategoryType.income;
  }

  bool get isExpense => direction == CategoryType.expense;
}
