import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

const _portName = 'ikuyo_data_migration';

/// Hanya satu pelaku yang boleh menyalin dan memigrasi database.
/// * Nama isolate menjaga satu proses (di Linux/Android kunci file tidak
/// * mencegah isolate lain dalam proses yang sama); kunci file menjaga proses
/// * lain
class MigrationGuard {
  final ReceivePort _port;
  final RandomAccessFile _lock;

  MigrationGuard._(this._port, this._lock);

  static Future<MigrationGuard?> tryAcquire(Directory database) async {
    final port = ReceivePort();
    // shortcut: nama ini bertahan selama proses hidup, juga kalau isolate
    // * pemiliknya mati tanpa sempat melepas (hot restart, atau engine Android
    // * dihancurkan saat migrasi); migrasi dianggap sedang berjalan sampai
    // * proses dimatikan. Ditangani di bagian 6 dan diuji di Android
    if (!IsolateNameServer.registerPortWithName(port.sendPort, _portName)) {
      port.close();
      return null;
    }
    RandomAccessFile? lock;
    try {
      lock = await File(
        '${database.path}/migration.lock',
      ).open(mode: FileMode.write);
      await lock.lock(FileLock.exclusive);
      return MigrationGuard._(port, lock);
    } on FileSystemException {
      await lock?.close();
      IsolateNameServer.removePortNameMapping(_portName);
      port.close();
      return null;
    }
  }

  Future<void> release() async {
    try {
      await _lock.unlock();
      await _lock.close();
    } finally {
      IsolateNameServer.removePortNameMapping(_portName);
      _port.close();
    }
  }
}
