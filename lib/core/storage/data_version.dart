import 'package:objectbox/objectbox.dart';

/// Versi data: sumber kebenaran apakah migrasi data tahap 4 sudah selesai.
/// Tidak ada baris berarti data masih format lama.
@Entity()
class DataVersion {
  @Id()
  int id;

  int version;

  @Property(type: PropertyType.date)
  DateTime updatedAt;

  DataVersion({this.id = 0, required this.version, DateTime? updatedAt})
    : updatedAt = updatedAt ?? DateTime.now();
}
