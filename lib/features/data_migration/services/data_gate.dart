import 'dart:io';

import 'package:ikuyo_finance/core/extensions/logger_extension.dart';
import 'package:ikuyo_finance/core/storage/data_version.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_migration.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_version_file.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferensi mata uang sebelum migrasi pertama. Setelah salah pilih, aplikasi
/// menimpa preferensinya; pemulihan tidak boleh menawarkan pilihan salah itu
Future<String?> preferenceBeforeMigration(SharedPreferences prefs) async {
  final saved = prefs.getString(StorageKeys.currencyBeforeMigration);
  if (saved != null) return saved.isEmpty ? null : saved;
  final current = prefs.getString(StorageKeys.currency);
  await prefs.setString(StorageKeys.currencyBeforeMigration, current ?? '');
  return current;
}

/// Instalasi baru tidak punya apa pun untuk dikonversi, jadi tanpa layar.
/// False kalau sudah ada database, atau penyiapannya gagal.
Future<bool> prepareNewInstall(
  DataMigration migration,
  String? preferredCurrency,
) async {
  if (File('${migration.database.path}/data.mdb').existsSync()) return false;
  try {
    await migration.run(
      preferredCurrency: preferredCurrency,
      chooseCurrency: (_) async => null,
      approveRounding: (_) async => false,
    );
    return true;
  } catch (e) {
    talker.warning('Instalasi baru gagal disiapkan: ${e.runtimeType}');
    return false;
  }
}

/// Apakah database boleh dipakai aplikasi. False berarti hanya layar migrasi
/// yang boleh jalan. Cermin yang mengaku sudah diperiksa lagi ke database.
Future<bool> isDataReady(Directory database) async {
  if (!isDataMigrated(database)) return false;
  final storage = ObjectBoxStorage();
  try {
    await storage.init(directory: database.path);
    try {
      if (readDataVersion(storage.store) >= currentDataVersion) return true;
      deleteDataVersionFile(database);
      return false;
    } finally {
      storage.close();
    }
  } catch (e) {
    talker.warning('Database belum bisa diperiksa: ${e.runtimeType}');
    return false;
  }
}
