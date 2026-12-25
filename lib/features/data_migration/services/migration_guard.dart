import 'dart:io';

import 'package:ikuyo_finance/objectbox.g.dart';

const _mutexPath = 'memory:ikuyo_data_migration';

/// Hanya satu pelaku yang boleh menyalin dan memigrasi database.
/// * Antar isolate: store ObjectBox di memori. Pembukaan kedua ditolak secara
/// * atomik selama pemiliknya hidup (juga saat sibuk), dan store tertutup
/// * sendiri kalau isolate pemiliknya mati tanpa melepas.
/// * Antar proses: kunci file (di Linux/Android kunci file tidak mencegah
/// * isolate lain dalam proses yang sama). Di Windows kunci milik isolate yang
/// * sudah mati baru lepas saat GC, jadi sementara masih terbaca sibuk
class MigrationGuard {
  final Store _mutex;
  final RandomAccessFile _lock;

  MigrationGuard._(this._mutex, this._lock);

  static Future<MigrationGuard?> tryAcquire(Directory database) async {
    final Store mutex;
    try {
      mutex = await openStore(directory: _mutexPath);
    } catch (_) {
      if (Store.isOpen(_mutexPath)) return null;
      rethrow;
    }
    RandomAccessFile? lock;
    try {
      lock = await File(
        '${database.path}/migration.lock',
      ).open(mode: FileMode.write);
      await lock.lock(FileLock.exclusive);
      return MigrationGuard._(mutex, lock);
    } on FileSystemException {
      await lock?.close();
      mutex.close();
      return null;
    }
  }

  Future<void> release() async {
    try {
      await _lock.unlock();
      await _lock.close();
    } finally {
      _mutex.close();
    }
  }
}
