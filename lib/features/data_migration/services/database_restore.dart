import 'dart:io';

import 'package:ikuyo_finance/features/data_migration/services/data_version_file.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_copy.dart';
import 'package:ikuyo_finance/features/data_migration/services/migration_guard.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

/// Menutup aplikasi, memulihkan [copy], lalu membuka lagi dari gerbang awal
typedef RestoreCopy = Future<void> Function(File copy);

/// Titik-titik pemulihan, untuk menghentikannya di test
enum RestoreStep { locked, saved, unmarked, staged, replaced }

enum RestoreFailure { busy, unreadable }

/// Pemulihan tidak dijalankan; database tetap seperti semula
class RestoreException implements Exception {
  final RestoreFailure reason;

  const RestoreException(this.reason);

  @override
  String toString() => 'RestoreException(${reason.name})';
}

/// Mengganti database dengan [copy]. Database sekarang disimpan dulu, jadi
/// pemulihan bisa dibatalkan.
/// * Aplikasi mati di titik mana pun: data.mdb seluruhnya lama atau seluruhnya
/// * salinan (diganti dengan satu rename), dan cermin versi sudah dihapus lebih
/// * dulu sehingga tugas latar berhenti dan gerbang awal memeriksa ulang
/// ! Database harus sudah ditutup oleh pemanggil
Future<void> restoreDatabase({
  required Directory database,
  required Directory copies,
  required File copy,
  Duration wait = const Duration(seconds: 30),
  void Function(RestoreStep step)? onStep,
}) async {
  await database.create(recursive: true);
  final guard = await MigrationGuard.acquire(database, wait: wait);
  if (guard == null) throw const RestoreException(RestoreFailure.busy);
  try {
    onStep?.call(RestoreStep.locked);
    if (Store.isOpen(database.path)) {
      throw const RestoreException(RestoreFailure.busy);
    }
    if (!await isReadableDatabase(copy)) {
      throw const RestoreException(RestoreFailure.unreadable);
    }
    final current = File('${database.path}/data.mdb');
    if (current.existsSync()) {
      await copyDatabase(database, copies, prefix: restoreCopyPrefix);
    }
    onStep?.call(RestoreStep.saved);
    deleteDataVersionFile(database);
    onStep?.call(RestoreStep.unmarked);
    await copyVerified(
      copy,
      current,
      onStaged: () {
        // * Sebelum file diganti, jadi kunci lama tidak pernah menempel pada
        // * data baru
        final lock = File('${database.path}/lock.mdb');
        if (lock.existsSync()) lock.deleteSync();
        onStep?.call(RestoreStep.staged);
      },
    );
    onStep?.call(RestoreStep.replaced);
  } finally {
    await guard.release();
  }
}
