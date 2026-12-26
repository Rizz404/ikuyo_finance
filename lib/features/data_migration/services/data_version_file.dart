import 'dart:io';

import 'package:ikuyo_finance/core/storage/data_version.dart';

File _versionFile(Directory database) => File('${database.path}/data_version');

/// Cermin [DataVersion] di samping data.mdb. Tugas latar membacanya SEBELUM
/// membuka database, dan berhenti kalau hasilnya false; sumber kebenarannya
/// tetap baris di database.
bool isDataMigrated(Directory database) {
  try {
    final text = _versionFile(database).readAsStringSync().trim();
    return int.parse(text) >= currentDataVersion;
  } on FileSystemException {
    return false;
  } on FormatException {
    return false;
  }
}

void deleteDataVersionFile(Directory database) {
  final file = _versionFile(database);
  if (file.existsSync()) file.deleteSync();
}

void writeDataVersionFile(Directory database) {
  if (isDataMigrated(database)) return;
  File('${database.path}/data_version.tmp')
    ..writeAsStringSync('$currentDataVersion', flush: true)
    ..renameSync(_versionFile(database).path);
}
