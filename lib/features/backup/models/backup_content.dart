/// Isi file backup: format lama (1.x/2.x) atau 3.0.0
abstract interface class BackupContent {
  String toJsonString();

  /// Jumlah data yang masih ada di satu tabel (`categories`, `assets`, ...)
  int count(String table);

  int get totalItems;
}
