// Migrasi yang terputus: hasilnya harus seluruhnya lama atau seluruhnya baru,
// dan menjalankannya lagi sama dengan migrasi tanpa gangguan. Memakai set
// terbesar yang tersedia (large-idr kalau IKUYO_MIGRATION_DATA diisi).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_version_file.dart';

import '../../support/migration_dump.dart';
import '../../support/migration_fixtures.dart';
import '../../support/migration_harness.dart';
import '../../support/test_logger.dart';

class _Interrupted implements Exception {}

// * Penghitungnya ikut di dalam closure: langkah konversi terpanggil di isolate
// * pekerja
void Function(MigrationStep) _interruptAt(MigrationStep step, int occurrence) {
  var seen = 0;
  return (now) {
    if (now == step && ++seen == occurrence) throw _Interrupted();
  };
}

void main() {
  setUpAll(bootstrapTestLogger);

  final fixture = migrationFixtures().last;
  final currency = currencyOf(fixture);
  final original = File('${fixture.directory.path}/db/data.mdb');
  late Dump before;
  late Dump after;

  setUpAll(() async {
    final reference = Install.fromFixture(fixture);
    before = await reference.dump();
    await reference.migrate(currency: currency);
    after = await reference.dump();
    reference.delete();
  });

  /// Isi database tanpa menyentuh yang asli
  Future<Dump> peek(Install install) async {
    final scratch = Install.empty()..database.createSync();
    File(
      '${install.database.path}/data.mdb',
    ).copySync('${scratch.database.path}/data.mdb');
    final dump = await scratch.dump();
    scratch.delete();
    return dump;
  }

  Future<void> expectRecovers(Install install, {required bool copied}) async {
    final pristine = original.readAsBytesSync();
    bool keptOriginal() => install.copyFiles.any(
      (f) => equals(pristine).matches(f.readAsBytesSync(), {}),
    );
    if (copied) expect(keptOriginal(), isTrue, reason: 'salinan awal');

    await install.migrate(currency: currency);
    expect(await install.dump(), after);
    expect(isDataMigrated(install.database), isTrue);
    expect(install.copyFiles.where((f) => !f.path.endsWith('.mdb')), isEmpty);
    if (copied) expect(keptOriginal(), isTrue, reason: 'salinan tertimpa');

    final copies = install.copyFiles.length;
    expect(await install.migrate(currency: currency), isNull);
    expect(await install.dump(), after);
    expect(install.copyFiles, hasLength(copies));
  }

  group('${fixture.name}: galat di tiap langkah', () {
    // * `converting` terpanggil sekali per jenis data (7 kali)
    final points = [
      for (final step in MigrationStep.values)
        for (var n = 1; n <= (step == MigrationStep.converting ? 7 : 1); n++)
          (step, n),
    ];

    for (final (step, occurrence) in points) {
      test('${step.name} #$occurrence', () async {
        final install = Install.fromFixture(fixture);
        addTearDown(install.delete);
        await expectLater(
          install.migrate(
            currency: currency,
            onStep: _interruptAt(step, occurrence),
          ),
          throwsA(isA<_Interrupted>()),
        );

        final committed = step.index >= MigrationStep.committed.index;
        expect(await peek(install), committed ? after : before);
        await expectRecovers(
          install,
          copied: step.index >= MigrationStep.copied.index,
        );
      });
    }
  });

  group('${fixture.name}: proses dimatikan paksa', () {
    final flutter =
        '${Platform.environment['FLUTTER_ROOT']}/bin/flutter'
        '${Platform.isWindows ? '.bat' : ''}';

    /// Menjalankan migrasi di proses lain dan mematikannya. Tanpa [delay],
    /// proses mematikan dirinya tepat di langkah [at]; dengan [delay], proses
    /// induk mematikannya dari luar sekian lama setelah langkah itu
    Future<void> kill(
      Install install,
      MigrationStep at, {
      Duration? delay,
    }) async {
      final process = await Process.start(
        flutter,
        [
          'test',
          '--no-pub',
          '--no-test-assets',
          'test/support/migration_kill_child.dart',
        ],
        runInShell: Platform.isWindows,
        environment: {
          'IKUYO_KILL_ROOT': install.root.path,
          'IKUYO_KILL_AT': at.name,
          'IKUYO_KILL_CURRENCY': currency.name,
          'IKUYO_KILL_SELF': '${delay == null}',
        },
      );
      final output = StringBuffer();
      final drained = Future.wait([
        process.stdout.transform(utf8.decoder).forEach(output.write),
        process.stderr.transform(utf8.decoder).forEach(output.write),
      ]);
      var exited = false;
      final exit = process.exitCode.then((code) {
        exited = true;
        return code;
      });
      final marker = File('${install.root.path}/child.pid');

      if (delay != null) {
        int? child;
        while (child == null && !exited) {
          await Future<void>.delayed(const Duration(milliseconds: 2));
          if (marker.existsSync()) {
            child = int.tryParse(marker.readAsStringSync());
          }
        }
        await Future<void>.delayed(delay);
        if (child != null) Process.killPid(child, ProcessSignal.sigkill);
      }

      final code = await exit;
      await drained;
      expect(marker.existsSync(), isTrue, reason: '$output');
      if (delay == null) expect(code, isNot(0), reason: '$output');
    }

    for (final step in [
      MigrationStep.copying,
      MigrationStep.copied,
      MigrationStep.converting,
      MigrationStep.converted,
      MigrationStep.verified,
      MigrationStep.committed,
    ]) {
      test('tepat di ${step.name}', () async {
        final install = Install.fromFixture(fixture);
        addTearDown(install.delete);

        await kill(install, step);

        final committed = step == MigrationStep.committed;
        expect(await peek(install), committed ? after : before);
        // * Cermin baru ditulis setelah commit, jadi tugas latar tetap berhenti
        expect(isDataMigrated(install.database), isFalse);
        await expectRecovers(install, copied: step != MigrationStep.copying);
      }, timeout: const Timeout(Duration(minutes: 5)));
    }

    // * Dari luar pada saat yang tidak ditentukan, termasuk selama commit
    for (final ms in [0, 5]) {
      test(
        'dari luar, ${ms}ms setelah pencocokan',
        () async {
          final install = Install.fromFixture(fixture);
          addTearDown(install.delete);

          await kill(
            install,
            MigrationStep.verified,
            delay: Duration(milliseconds: ms),
          );

          expect(await peek(install), anyOf(equals(before), equals(after)));
          await expectRecovers(install, copied: true);
        },
        timeout: const Timeout(Duration(minutes: 5)),
      );
    }
  });
}
