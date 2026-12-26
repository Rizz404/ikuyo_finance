// Penjaga migrasi: pulih kalau pemiliknya mati, tidak pernah dua sekaligus.
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/features/data_migration/services/migration_guard.dart';

/// Isolate yang memegang penjaga sampai disuruh melepas atau dimatikan
class _Owner {
  final Isolate isolate;
  final SendPort commands;
  final Future<Object?> exited;
  final bool acquired;

  _Owner(this.isolate, this.commands, this.exited, this.acquired);

  static Future<_Owner> spawn(Directory database) async {
    final ready = ReceivePort();
    final exit = ReceivePort();
    final isolate = await Isolate.spawn(_run, (
      database.path,
      ready.sendPort,
    ), onExit: exit.sendPort);
    final (commands, acquired) = await ready.first as (SendPort, bool);
    return _Owner(isolate, commands, exit.first, acquired);
  }

  static Future<void> _run((String, SendPort) args) async {
    final guard = await MigrationGuard.tryAcquire(Directory(args.$1));
    final commands = ReceivePort();
    args.$2.send((commands.sendPort, guard != null));
    await for (final command in commands) {
      if (command == 'busy') {
        // * Sibuk sinkron seperti saat konversi: event loop tidak jalan
        final until = DateTime.now().add(const Duration(seconds: 2));
        while (DateTime.now().isBefore(until)) {}
      } else {
        await guard?.release();
        commands.close();
      }
    }
  }

  Future<void> kill() async {
    isolate.kill(priority: Isolate.immediate);
    await exited;
  }

  Future<void> stop() async {
    commands.send('stop');
    await exited;
  }
}

/// Di Windows kunci file isolate yang mati baru lepas saat GC
Future<MigrationGuard?> _acquireAfterDeath(Directory database) async {
  for (var i = 0; i < 200; i++) {
    final guard = await MigrationGuard.tryAcquire(database);
    if (guard != null) return guard;
    List.generate(2000, (_) => List.filled(1000, 0));
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  return null;
}

/// Seperti pekerja konversi: menulis sinkron tanpa memegang penjaga sendiri
void _write(SendPort ready) => MigrationGuard.whileWriting(() {
  ready.send(true);
  final until = DateTime.now().add(const Duration(seconds: 2));
  while (DateTime.now().isBefore(until)) {}
});

void main() {
  late Directory database;

  setUp(() => database = Directory.systemTemp.createTempSync('ikuyo_guard_'));
  tearDown(() => database.deleteSync(recursive: true));

  test('pemilik yang mati tanpa melepas tidak mengunci selamanya', () async {
    final owner = await _Owner.spawn(database);
    expect(owner.acquired, isTrue);
    expect(await MigrationGuard.tryAcquire(database), isNull);

    await owner.kill();

    final guard = await _acquireAfterDeath(database);
    expect(guard, isNotNull);
    await guard!.release();
  });

  test('pemilik yang hidup tidak diambil alih, juga saat sibuk', () async {
    final owner = await _Owner.spawn(database);
    owner.commands.send('busy');
    await Future<void>.delayed(const Duration(milliseconds: 200));

    expect(await MigrationGuard.tryAcquire(database), isNull);

    await owner.stop();
    final guard = await MigrationGuard.tryAcquire(database);
    expect(guard, isNotNull);
    await guard!.release();
  });

  test('pekerja yang masih menulis menahan penjaga, walau pemiliknya sudah '
      'tidak memegangnya', () async {
    final ready = ReceivePort();
    final exit = ReceivePort();
    await Isolate.spawn(_write, ready.sendPort, onExit: exit.sendPort);
    await ready.first;

    expect(await MigrationGuard.tryAcquire(database), isNull);

    await exit.first;
    final guard = await MigrationGuard.tryAcquire(database);
    expect(guard, isNotNull);
    await guard!.release();
  });

  test('dari banyak pelaku serentak hanya satu yang menang', () async {
    for (var round = 0; round < 5; round++) {
      final owners = await Future.wait([
        for (var i = 0; i < 8; i++) _Owner.spawn(database),
      ]);

      expect(owners.where((o) => o.acquired), hasLength(1));

      await Future.wait([for (final o in owners) o.stop()]);
    }
  });
}
