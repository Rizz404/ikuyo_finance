import 'dart:io';

import 'package:ikuyo_finance/objectbox.g.dart';

const _mutexPath = 'memory:ikuyo_data_migration';
const _writingPath = 'memory:ikuyo_data_writing';

/// Hanya satu pelaku yang boleh memakai database sendirian: migrasi,
/// pemulihan salinan, atau tugas latar.
/// * Antar isolate: store ObjectBox di memori. Pembukaan kedua ditolak secara
/// * atomik selama pemiliknya hidup (juga saat sibuk), dan store tertutup
/// * sendiri kalau isolate pemiliknya mati tanpa melepas.
/// * Antar proses: kunci file (di Linux/Android kunci file tidak mencegah
/// * isolate lain dalam proses yang sama). Di Windows kunci milik isolate yang
/// * sudah mati baru lepas saat GC, jadi sementara masih terbaca sibuk
/// ! Kalau pemilik mati tepat di tengah transaksi tulis, percobaan ulang
/// ! menggantung sampai proses ditutup
class MigrationGuard {
  final Store _mutex;
  final RandomAccessFile _lock;

  MigrationGuard._(this._mutex, this._lock);

  /// Dipanggil isolate pekerja selama menulis: pekerja bisa hidup lebih lama
  /// daripada isolate pemilik penjaga
  static T whileWriting<T>(T Function() write) {
    final marker = Store(getObjectBoxModel(), directory: _writingPath);
    try {
      return write();
    } finally {
      marker.close();
    }
  }

  static Future<MigrationGuard?> tryAcquire(Directory database) async {
    final Store mutex;
    try {
      mutex = await openStore(directory: _mutexPath);
    } catch (_) {
      if (Store.isOpen(_mutexPath)) return null;
      rethrow;
    }
    if (Store.isOpen(_writingPath)) {
      mutex.close();
      return null;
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

  /// Menunggu sampai [wait] kalau sedang dipegang pelaku lain
  static Future<MigrationGuard?> acquire(
    Directory database, {
    required Duration wait,
  }) async {
    final until = DateTime.now().add(wait);
    while (true) {
      final guard = await tryAcquire(database);
      if (guard != null || !DateTime.now().isBefore(until)) return guard;
      await Future<void>.delayed(const Duration(milliseconds: 200));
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
