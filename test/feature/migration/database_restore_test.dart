// Pulihkan dari salinan (bagian 6, perbaikan).
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_gate.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_version_file.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_copy.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_restore.dart';
import 'package:ikuyo_finance/features/data_migration/services/migration_guard.dart';
import 'package:ikuyo_finance/objectbox.g.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/migration_dump.dart';
import '../../support/migration_fixtures.dart';
import '../../support/migration_harness.dart';
import '../../support/test_logger.dart';

class _Interrupted implements Exception {}

Map<String, int> _balances(Dump dump) => {
  for (final MapEntry(key: id, value: asset) in dump['assets']!.entries)
    if (asset['deletedAt'] == null)
      asset['ulid'] as String: dump['transactions']!.values
          .where((t) => t['assetId'] == id && t['deletedAt'] == null)
          .fold(
            asset['openingBalanceMinor'] as int,
            (sum, t) =>
                sum + (t['type'] == 1 ? -1 : 1) * (t['amountMinor'] as int),
          ),
};

Map<String, int> _expected(MigrationFixture fixture) {
  final scale = pow(
    10,
    Currency.currencies[currencyOf(fixture)]!.decimalDigits,
  );
  return {
    for (final a in fixture.expected['assets'] as List)
      (a['ulid'] as String).toUpperCase(): ((a['balance'] as num) * scale)
          .round(),
  };
}

/// Isi database tanpa menyentuh yang asli
Future<Dump> _peek(File data) async {
  final scratch = Install.empty()..database.createSync();
  data.copySync('${scratch.database.path}/data.mdb');
  final dump = await scratch.dump();
  scratch.delete();
  return dump;
}

File _data(Install install) => File('${install.database.path}/data.mdb');

void main() {
  setUpAll(bootstrapTestLogger);

  final usd = [
    for (final fixture in migrationFixtures())
      if (fixture.name.endsWith('normal-usd')) fixture,
  ];

  for (final fixture in usd) {
    test('${fixture.name}: salah dipilih IDR, dipulihkan, lalu USD', () async {
      final install = Install.fromFixture(fixture);
      addTearDown(install.delete);
      final legacy = await _peek(_data(install));

      final wrong = await install.migrate(currency: CurrencyCode.idr);
      final migratedWrong = await install.dump();

      await restoreDatabase(
        database: install.database,
        copies: install.copies,
        copy: wrong!.copy,
      );

      expect(isDataMigrated(install.database), isFalse);
      expect(await isDataReady(install.database), isFalse);
      expect(await _peek(_data(install)), legacy);

      final report = await install.migrate(currency: CurrencyCode.usd);

      expect(report!.currency, CurrencyCode.usd);
      expect(_balances(await install.dump()), _expected(fixture));
      expect(await isDataReady(install.database), isTrue);

      // * Pemulihannya sendiri bisa dibatalkan
      final undo = install.copyFiles.singleWhere(
        (f) => f.uri.pathSegments.last.startsWith(restoreCopyPrefix),
      );
      expect(await _peek(undo), migratedWrong);
      await restoreDatabase(
        database: install.database,
        copies: install.copies,
        copy: undo,
      );
      expect(await install.migrate(), isNull);
      expect(await install.dump(), migratedWrong);
    });
  }

  group('terputus atau ditolak', () {
    final fixture = migrationFixtures().first;
    late Install install;
    late File copy;
    late Dump legacy;
    late Dump migrated;

    setUp(() async {
      install = Install.fromFixture(fixture);
      legacy = await _peek(_data(install));
      copy = (await install.migrate(currency: currencyOf(fixture)))!.copy;
      migrated = await install.dump();
    });
    tearDown(() => install.delete());

    Future<void> restore({
      File? from,
      Duration wait = const Duration(seconds: 30),
      void Function(RestoreStep)? onStep,
    }) => restoreDatabase(
      database: install.database,
      copies: install.copies,
      copy: from ?? copy,
      wait: wait,
      onStep: onStep,
    );

    Future<void> expectRecovers(RestoreStep step) async {
      final replaced = step == RestoreStep.replaced;
      expect(await _peek(_data(install)), replaced ? legacy : migrated);
      // * Tugas latar berhenti membaca begitu cermin dihapus
      expect(
        isDataMigrated(install.database),
        step.index < RestoreStep.unmarked.index,
      );
      expect(await _peek(copy), legacy, reason: 'salinan utuh');

      await restore();
      expect(await _peek(_data(install)), legacy);
      expect(isDataMigrated(install.database), isFalse);
    }

    for (final step in RestoreStep.values) {
      test('galat di ${step.name}', () async {
        await expectLater(
          restore(
            onStep: (now) {
              if (now == step) throw _Interrupted();
            },
          ),
          throwsA(isA<_Interrupted>()),
        );
        await expectRecovers(step);
      });
    }

    for (final step in [
      RestoreStep.unmarked,
      RestoreStep.staged,
      RestoreStep.replaced,
    ]) {
      test(
        'proses dimatikan paksa di ${step.name}',
        () async {
          final flutter =
              '${Platform.environment['FLUTTER_ROOT']}/bin/flutter'
              '${Platform.isWindows ? '.bat' : ''}';
          final result = await Process.run(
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
              'IKUYO_KILL_AT': step.name,
              'IKUYO_KILL_COPY': copy.path,
            },
            stdoutEncoding: utf8,
            stderrEncoding: utf8,
          );
          expect(
            File('${install.root.path}/child.pid').existsSync(),
            isTrue,
            reason: '${result.stdout}${result.stderr}',
          );
          expect(result.exitCode, isNot(0));

          await expectRecovers(step);
        },
        timeout: const Timeout(Duration(minutes: 5)),
      );
    }

    test('salinan rusak ditolak tanpa mengubah apa pun', () async {
      final broken = File('${install.copies.path}/rusak.mdb')
        ..writeAsStringSync('bukan database');

      await expectLater(
        restore(from: broken),
        throwsA(
          isA<RestoreException>().having(
            (e) => e.reason,
            'reason',
            RestoreFailure.unreadable,
          ),
        ),
      );

      expect(await install.dump(), migrated);
      expect(isDataMigrated(install.database), isTrue);
    });

    Future<void> expectBusy() => expectLater(
      restore(wait: const Duration(milliseconds: 300)),
      throwsA(
        isA<RestoreException>().having(
          (e) => e.reason,
          'reason',
          RestoreFailure.busy,
        ),
      ),
    );

    test('menunggu pemegang penjaga, lalu menyerah tanpa mengubah', () async {
      final guard = (await MigrationGuard.tryAcquire(install.database))!;
      await expectBusy();
      await guard.release();
      expect(await install.dump(), migrated);

      await restore();
      expect(await _peek(_data(install)), legacy);
    });

    test('database yang masih terbuka tidak diganti', () async {
      final store = await openStore(directory: install.database.path);
      await expectBusy();
      store.close();
      expect(await install.dump(), migrated);
    });
  });

  test('preferensi sebelum migrasi bertahan setelah ditimpa', () async {
    SharedPreferences.setMockInitialValues({StorageKeys.currency: 'usd'});
    final prefs = await SharedPreferences.getInstance();
    expect(await preferenceBeforeMigration(prefs), 'usd');

    await prefs.setString(StorageKeys.currency, 'idr');

    expect(await preferenceBeforeMigration(prefs), 'usd');
  });

  test('tanpa preferensi tetap tanpa preferensi', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(await preferenceBeforeMigration(prefs), isNull);

    await prefs.setString(StorageKeys.currency, 'idr');

    expect(await preferenceBeforeMigration(prefs), isNull);
  });
}
