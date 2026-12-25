import 'package:objectbox/objectbox.dart';

/// Versi data yang dihasilkan migrasi tahap 4
const currentDataVersion = 1;

/// Versi data: sumber kebenaran apakah migrasi data tahap 4 sudah selesai.
/// Tidak ada baris berarti data masih format lama.
@Entity()
class DataVersion {
  @Id()
  int id;

  int version;

  /// Mata uang nominal sebelum migrasi; dipakai transaksi tanpa aset
  String? legacyCurrency;

  @Property(type: PropertyType.date)
  DateTime updatedAt;

  DataVersion({
    this.id = 0,
    required this.version,
    this.legacyCurrency,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();
}
