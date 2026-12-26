// Kasus yang tidak ada di data uji: pembatalan, penjagaan, pencocokan, dan log.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/utils/logger.dart' as app_logger;
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/backup/models/backup_data.dart';
import 'package:ikuyo_finance/features/backup/models/backup_v3.dart';
import 'package:ikuyo_finance/features/backup/services/backup_v3_store.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_migration.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_version_file.dart';
import 'package:ikuyo_finance/features/data_migration/services/legacy_converter.dart';
import 'package:ikuyo_finance/features/data_migration/services/migration_guard.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

import '../../support/migration_harness.dart';
import '../../support/test_logger.dart';

const _secrets = ['Dompet Rahasia', 'Kopi Rahasia', 'Makan Rahasia'];

/// Satu aset, satu kategori, transaksi, anggaran, grup, dan item (format lama)
void _seed(Store store, {double amount = 25000, double balance = 1000000}) {
  final asset = Asset(name: _secrets[0], type: 0, balance: balance);
  final food = Category(name: _secrets[2], type: CategoryType.expense.index);
  store.box<Asset>().put(asset);
  store.box<Category>().put(food);
  final tx = Transaction(amount: amount, description: _secrets[1])
    ..asset.target = asset
    ..category.target = food;
  store.box<Transaction>().put(tx);
  store.box<Budget>().put(Budget(amountLimit: 500000)..category.target = food);
  final group = AutoTransactionGroup(
    name: 'Bulanan',
    startDate: DateTime(2026, 1, 1),
    nextExecutedAt: DateTime(2026, 12, 1, 8, 5),
  );
  store.box<AutoTransactionGroup>().put(group);
  store.box<AutoTransactionItem>().put(
    AutoTransactionItem()
      ..group.target = group
      ..transaction.target = tx,
  );
}

Future<MigrationException> _failure(Future<Object?> run) async {
  try {
    await run;
  } on MigrationException catch (e) {
    return e;
  }
  throw TestFailure('migrasi seharusnya tidak dijalankan');
}

List<int> _bytes(File file) => file.readAsBytesSync();

// * Fungsi tingkat atas: closure isolate tidak boleh menangkap state test
Future<bool> _isBusyElsewhere(String database) => Isolate.run(
  () async => await MigrationGuard.tryAcquire(Directory(database)) == null,
);

/// Dibuat di fungsi tingkat atas supaya bisa dikirim ke isolate pekerja
void Function(MigrationStep) _recordMirror(File log, Directory database) =>
    (step) => log.writeAsStringSync(
      '${step.name} ${isDataMigrated(database)}\n',
      mode: FileMode.append,
      flush: true,
    );

void main() {
  setUpAll(bootstrapTestLogger);

  late Install install;
  setUp(() async => install = await Install.seeded(_seed));
  tearDown(() => install.delete());

  /// Mengganti instalasi bawaan; [seed] null berarti instalasi baru
  Future<void> reseed(void Function(Store store)? seed) async {
    install.delete();
    install = seed == null ? Install.empty() : await Install.seeded(seed);
  }

  test('pilihan awal mata uang mengikuti tabel rencana', () {
    for (final (stored, fractional, preselected, warn) in [
      (null, false, CurrencyCode.idr, false),
      (null, true, null, true),
      (CurrencyCode.idr, false, CurrencyCode.idr, false),
      (CurrencyCode.idr, true, null, true),
      (CurrencyCode.usd, false, CurrencyCode.usd, false),
      (CurrencyCode.usd, true, CurrencyCode.usd, false),
    ]) {
      expect(
        suggestCurrency(stored, fractional: fractional),
        (preselected, warn),
        reason: '$stored $fractional',
      );
    }
  });

  group('tidak dijalankan', () {
    test('mata uang tidak dipilih', () async {
      final before = await install.dump();

      final failure = await _failure(install.migrate(currency: null));

      expect(failure.reason, MigrationFailure.currencyNotChosen);
      expect(await install.dump(), before);
      expect(isDataMigrated(install.database), isFalse);
    });

    test(
      'pembulatan ditolak; percobaan berulang tidak menimpa salinan',
      () async {
        await reseed((s) => _seed(s, amount: 1500.5));
        // * Dibaca setelah dump: membuka database bisa menulis ke data.mdb
        final before = await install.dump();
        final original = _bytes(File('${install.database.path}/data.mdb'));

        for (var i = 0; i < 4; i++) {
          final failure = await _failure(install.migrate(approve: false));
          expect(failure.reason, MigrationFailure.roundingDeclined);
          expect(failure.rounding.single.value, 1500.5);
          expect(failure.rounding.single.minor, 1501);
        }

        expect(await install.dump(), before);
        expect(install.copyFiles.map(_bytes), [original]);
      },
    );

    test('dua ID menjadi sama setelah huruf besar', () async {
      await reseed((store) {
        _seed(store);
        final asset = store.box<Asset>().getAll().single;
        for (final ulid in [
          '01arz3ndektsv4rrffq69g5fav',
          '01ARZ3NDEKTSV4RRFFQ69G5FAV',
        ]) {
          store.box<Transaction>().put(
            Transaction(amount: 1, ulid: ulid)..asset.target = asset,
          );
        }
      });
      final before = await install.dump();

      final failure = await _failure(install.migrate());

      expect(failure.reason, MigrationFailure.idCollision);
      expect(failure.rows.map((r) => r.ulid), [
        '01arz3ndektsv4rrffq69g5fav',
        '01ARZ3NDEKTSV4RRFFQ69G5FAV',
      ]);
      expect(await install.dump(), before);
    });

    test('ID log yang bentrok juga membatalkan', () async {
      await reseed((store) {
        _seed(store);
        for (final ulid in [
          '01arz3ndektsv4rrffq69g5fav',
          '01ARZ3NDEKTSV4RRFFQ69G5FAV',
        ]) {
          store.box<AutoTransactionLog>().put(
            AutoTransactionLog(
              ulid: ulid,
              scheduledAt: DateTime(2026),
              executedAt: DateTime(2026),
            ),
          );
        }
      });

      final failure = await _failure(install.migrate());

      expect(failure.reason, MigrationFailure.idCollision);
      expect(failure.rows.map((r) => r.entity).toSet(), {DataEntity.autoLog});
    });

    test('nominal tidak bisa dikonversi, dan datanya disebutkan', () async {
      await reseed((s) => _seed(s, amount: double.infinity));
      final before = await install.dump();

      final failure = await _failure(install.migrate());

      expect(failure.reason, MigrationFailure.amountNotConvertible);
      expect(failure.rows.single.entity, DataEntity.transaction);
      expect(failure.rows.single.label, _secrets[1]);
      expect(failure.rows.single.value, 'Infinity');
      expect(await install.dump(), before);
    });
  });

  group('konversi', () {
    test('selisih pembulatan pindah ke saldo awal, saldo tetap', () async {
      await reseed((s) => _seed(s, amount: 1500.5));
      late MigrationCheck seen;

      final report =
          await DataMigration(
            database: install.database,
            copies: install.copies,
          ).run(
            preferredCurrency: null,
            chooseCurrency: (_) async => CurrencyCode.idr,
            approveRounding: (check) async {
              seen = check;
              return true;
            },
          );

      expect(seen.openingShift.values.single, closeTo(0.5, 1e-9));
      expect(report!.openingBalances.values.single, 1000000 + 1501);
    });

    test('nominal yang menjadi nol dilaporkan', () async {
      await reseed((s) => _seed(s, amount: 0.3));

      final report = await install.migrate();

      expect(
        report!.issues
            .where((i) => i.kind == DataIssueKind.amountNotPositive)
            .map((i) => (i.entity, i.value)),
        [(DataEntity.transaction, '0'), (DataEntity.autoItem, '0')],
      );
      expect(report.rounding.map((r) => (r.value, r.minor)), [(0.3, 0)]);
    });

    test('kolom baru yang sudah terisi diabaikan', () async {
      final clean = Install.empty()..database.createSync();
      addTearDown(clean.delete);
      File(
        '${install.database.path}/data.mdb',
      ).copySync('${clean.database.path}/data.mdb');
      await install.open((store) {
        final asset = store.box<Asset>().getAll().single
          ..openingBalanceMinor = 7
          ..currency = 'usd';
        store.box<Asset>().put(asset);
        final tx = store.box<Transaction>().getAll().single
          ..amountMinor = 999
          ..occurredOn = '1999-01-01'
          ..isAdjustment = true
          ..recurringItemUlid = 'x'
          ..scheduledFor = 'y';
        store.box<Transaction>().put(tx);
        final budget = store.box<Budget>().getAll().single
          ..amountLimitMinor = 1
          ..currency = 'jpy';
        store.box<Budget>().put(budget);
        final group = store.box<AutoTransactionGroup>().getAll().single
          ..effectiveFrom = '1999-01-01T00:00';
        store.box<AutoTransactionGroup>().put(group);
        final item = store.box<AutoTransactionItem>().getAll().single
          ..amountMinor = 5
          ..description = 'salah';
        store.box<AutoTransactionItem>().put(item);
      });

      await clean.migrate();
      await install.migrate();

      expect(await install.dump(), await clean.dump());
    });

    test(
      'relasi yang menggantung tidak diubah dan tidak menggagalkan',
      () async {
        await reseed((store) {
          _seed(store);
          final asset = Asset(name: 'x', type: 0);
          final category = Category(name: 'x', type: 1);
          store.box<Asset>().put(asset);
          store.box<Category>().put(category);
          store.box<Asset>().remove(asset.id);
          store.box<Category>().remove(category.id);
          final t = store.box<Transaction>().getAll().single
            ..asset.targetId = asset.id
            ..category.targetId = category.id;
          store.box<Transaction>().put(t);
          final b = store.box<Budget>().getAll().single
            ..category.targetId = category.id;
          store.box<Budget>().put(b);
        });
        final before = await install.dump();

        await install.migrate();
        final after = await install.dump();

        for (final (table, column) in [
          ('transactions', 'assetId'),
          ('transactions', 'categoryId'),
          ('budgets', 'categoryId'),
        ]) {
          expect(
            after[table]!.values.single[column],
            before[table]!.values.single[column],
            reason: '$table.$column',
          );
          expect(before[table]!.values.single[column], isNot(0));
        }
        expect(after['assets']!.values.single['openingBalanceMinor'], 1000000);
      },
    );

    test('baris terhapus ikut dikonversi tetapi tidak dihitung', () async {
      await reseed((store) {
        _seed(store);
        final asset = store.box<Asset>().getAll().single;
        for (final amount in [500.0, double.nan]) {
          store.box<Transaction>().put(
            Transaction(amount: amount, type: 1, deletedAt: DateTime.now())
              ..asset.target = asset,
          );
        }
      });

      final report = await install.migrate();
      final after = await install.dump();

      final deleted = after['transactions']!.values.where(
        (t) => t['deletedAt'] != null,
      );
      expect(deleted.map((t) => t['amountMinor']), [500, null]);
      expect(
        deleted.every(
          (t) => (t['ulid'] as String) == (t['ulid'] as String).toUpperCase(),
        ),
        isTrue,
      );
      expect(report!.openingBalances.values.single, 1000000 + 25000);
    });

    test(
      'template menjadi milik item; item tanpa template dinonaktifkan',
      () async {
        await reseed((store) {
          _seed(store);
          final group = store.box<AutoTransactionGroup>().getAll().single;
          store.box<AutoTransactionItem>().put(
            AutoTransactionItem(sortOrder: 1)..group.target = group,
          );
        });

        await install.migrate();
        final after = await install.dump();
        final items = after['autoItems']!.values.toList();

        expect(items[0]['amountMinor'], 25000);
        expect(items[0]['type'], CategoryType.expense.index);
        expect(items[0]['description'], _secrets[1]);
        expect(items[0]['isActive'], isTrue);
        expect(items[0]['assetId'], isNot(0));
        expect(items[1]['amountMinor'], isNull);
        expect(items[1]['isActive'], isFalse);
        expect(
          after['autoGroups']!.values.single['effectiveFrom'],
          '2026-12-01T08:00',
        );
        expect(
          after['autoGroups']!.values.single['nextScheduledFor'],
          '2026-12-01T08:00',
        );
      },
    );
  });

  group('versi data dan salinan', () {
    test('instalasi baru tidak disalin dan langsung versi baru', () async {
      await reseed(null);

      expect(await install.migrate(currency: null), isNull);

      expect(isDataMigrated(install.database), isTrue);
      expect(install.copyFiles, isEmpty);
      expect((await install.dump())['version']!.values.single['version'], 1);
    });

    test(
      'database kosong sisa instalasi yang terputus tidak disalin',
      () async {
        await reseed((_) {});

        expect(await install.migrate(currency: null), isNull);

        expect(isDataMigrated(install.database), isTrue);
        expect(install.copyFiles, isEmpty);
      },
    );

    test('cermin hilang dipulihkan tanpa mengganti salinan lama', () async {
      await install.migrate();
      final copy = install.copyFiles.single;
      final bytes = _bytes(copy);
      File('${install.database.path}/data_version').deleteSync();

      expect(await install.migrate(currency: null), isNull);

      expect(isDataMigrated(install.database), isTrue);
      expect(install.copyFiles.map((f) => f.path), [copy.path]);
      expect(_bytes(copy), bytes);
    });

    test('cermin yang mengaku sudah tidak dipercaya', () async {
      final original = _bytes(File('${install.database.path}/data.mdb'));
      File('${install.database.path}/data_version').writeAsStringSync('1');

      expect(await install.migrate(), isNotNull);

      expect(install.copyFiles.map(_bytes), [original]);
    });

    test(
      'cermin rusak dianggap belum, sisa salinan terputus dibuang',
      () async {
        File('${install.database.path}/data_version').writeAsStringSync('');
        expect(isDataMigrated(install.database), isFalse);
        install.copies.createSync();
        File('${install.copies.path}/copy.tmp').writeAsStringSync('setengah');

        await install.migrate();

        expect(install.copyFiles.single.path, endsWith('.mdb'));
      },
    );

    test('tugas latar melihat data lama sampai commit selesai', () async {
      final log = File('${install.root.path}/langkah.txt');

      await install.migrate(onStep: _recordMirror(log, install.database));

      final seen = {
        for (final line in log.readAsLinesSync())
          line.split(' ').first: line.split(' ').last == 'true',
      };
      expect(seen.keys, containsAll(MigrationStep.values.map((s) => s.name)));
      for (final MapEntry(:key, :value) in seen.entries) {
        expect(value, key == MigrationStep.done.name, reason: key);
      }
    });
  });
  group('hanya satu pelaku', () {
    test('pelaku kedua berhenti tanpa menyalin atau membuka', () async {
      final choice = Completer<CurrencyCode?>();
      final asked = Completer<void>();
      final first =
          DataMigration(database: install.database, copies: install.copies).run(
            preferredCurrency: null,
            chooseCurrency: (_) {
              asked.complete();
              return choice.future;
            },
            approveRounding: (_) async => true,
          );
      await asked.future;
      final copies = install.copyFiles.length;

      final second = await _failure(install.migrate());
      final otherIsolate = await _isBusyElsewhere(install.database.path);

      expect(second.reason, MigrationFailure.busy);
      expect(otherIsolate, isTrue);
      expect(install.copyFiles, hasLength(copies));
      choice.complete(CurrencyCode.idr);
      expect(await first, isNotNull);
      final guard = await MigrationGuard.tryAcquire(install.database);
      expect(guard, isNotNull);
      await guard!.release();
    });

    test('proses lain yang memegang kunci file', () async {
      final script = File('${install.root.path}/lock.dart')
        ..writeAsStringSync('''
import 'dart:io';
void main(List<String> args) {
  final file = File(args.single).openSync(mode: FileMode.write);
  file.lockSync(FileLock.exclusive);
  stdout.writeln('locked');
  stdin.readLineSync();
}
''');
      final dart =
          '${Platform.environment['FLUTTER_ROOT']}/bin/cache/dart-sdk/bin/'
          'dart${Platform.isWindows ? '.exe' : ''}';
      final process = await Process.start(dart, [
        script.path,
        '${install.database.path}/migration.lock',
      ]);
      addTearDown(process.kill);
      await process.stdout
          .transform(utf8.decoder)
          .firstWhere((line) => line.contains('locked'));

      final failure = await _failure(install.migrate());

      expect(failure.reason, MigrationFailure.busy);
      expect(install.copyFiles, isEmpty);
      process.stdin.writeln();
      await process.exitCode;
      expect(await install.migrate(), isNotNull);
    });
  });

  group('pencocokan menggagalkan hasil yang salah', () {
    final corruptions = <(String, String), void Function(Store)>{
      ('nominal', 'nominal transaksi'): (s) {
        final t = s.box<Transaction>().getAll().single..amountMinor = 25001;
        s.box<Transaction>().put(t);
      },
      ('arah', 'arah transaksi'): (s) {
        final t = s.box<Transaction>().getAll().single
          ..type = CategoryType.income.index;
        s.box<Transaction>().put(t);
      },
      ('relasi', 'relasi transaksi'): (s) {
        final t = s.box<Transaction>().getAll().single;
        t.category.targetId = 0;
        s.box<Transaction>().put(t);
      },
      ('saldo awal', 'saldo aset'): (s) {
        final a = s.box<Asset>().getAll().single;
        a.openingBalanceMinor = a.openingBalanceMinor! + 1;
        s.box<Asset>().put(a);
      },
      ('status hapus', 'status hapus transaksi'): (s) {
        final t = s.box<Transaction>().getAll().single
          ..deletedAt = DateTime.now();
        s.box<Transaction>().put(t);
      },
      ('baris hilang', 'jumlah anggaran'): (s) => s.box<Budget>().removeAll(),
      ('ID', 'ID aset'): (s) {
        final a = s.box<Asset>().getAll().single;
        a.ulid = a.ulid.toLowerCase();
        s.box<Asset>().put(a);
      },
      ('kolom lama', 'saldo lama aset'): (s) {
        final a = s.box<Asset>().getAll().single..balance = 0;
        s.box<Asset>().put(a);
      },
      ('template item', 'template item'): (s) {
        final i = s.box<AutoTransactionItem>().getAll().single..amountMinor = 1;
        s.box<AutoTransactionItem>().put(i);
      },
      ('mata uang', 'mata uang anggaran'): (s) {
        final b = s.box<Budget>().getAll().single..currency = 'usd';
        s.box<Budget>().put(b);
      },
    };

    for (final MapEntry(key: (name, detail), value: corrupt)
        in corruptions.entries) {
      test(name, () async {
        final before = await install.dump();

        final error = await install.open((store) {
          try {
            store.runInTransaction(TxMode.write, () {
              convertAndVerify(
                store,
                CurrencyCode.idr,
                onStep: (step) {
                  if (step == MigrationStep.converted) corrupt(store);
                },
              );
            });
          } on MigrationException catch (e) {
            return e;
          }
          return null;
        });

        expect(error?.reason, MigrationFailure.verificationFailed);
        expect(error?.detail, startsWith(detail));
        expect(await install.dump(), before);
      });
    }
  });

  group('kasus batas', () {
    test('selisih satu pada nominal sangat besar tetap tertangkap', () async {
      await reseed((s) => _seed(s, amount: 900000000000, balance: 0));

      final error = await install.open((store) {
        try {
          store.runInTransaction(TxMode.write, () {
            convertAndVerify(
              store,
              CurrencyCode.idr,
              onStep: (step) {
                if (step != MigrationStep.converted) return;
                final t = store.box<Transaction>().getAll().single
                  ..amountMinor = 900000000001;
                store.box<Transaction>().put(t);
              },
            );
          });
        } on MigrationException catch (e) {
          return e;
        }
        return null;
      });

      expect(error?.reason, MigrationFailure.verificationFailed);
      expect(error?.detail, startsWith('nominal transaksi'));
    });

    test('desimal pada nominal sangat besar tetap minta persetujuan', () async {
      await reseed((s) => _seed(s, amount: 1000000000000.5));

      final failure = await _failure(install.migrate(approve: false));

      expect(failure.reason, MigrationFailure.roundingDeclined);
    });

    test('pembulatan tidak ditanyakan kalau migrasi pasti batal', () async {
      await reseed((store) {
        _seed(store, amount: 1500.5);
        store.box<Transaction>().put(
          Transaction(amount: double.nan)
            ..asset.target = store.box<Asset>().getAll().single,
        );
      });
      var asked = false;

      final failure = await _failure(
        DataMigration(database: install.database, copies: install.copies).run(
          preferredCurrency: null,
          chooseCurrency: (_) async => CurrencyCode.idr,
          approveRounding: (_) async => asked = true,
        ),
      );

      expect(failure.reason, MigrationFailure.amountNotConvertible);
      expect(asked, isFalse);
    });

    test('salinan gagal berarti migrasi tidak dimulai', () async {
      final before = await install.dump();
      // * Folder salinan tidak bisa dibuat karena namanya sudah dipakai file
      File(install.copies.path).writeAsStringSync('');

      await expectLater(install.migrate(), throwsA(isA<FileSystemException>()));

      expect(await install.dump(), before);
      expect(isDataMigrated(install.database), isFalse);
      final guard = await MigrationGuard.tryAcquire(install.database);
      expect(guard, isNotNull);
      await guard!.release();
    });

    test('instalasi baru bisa diekspor sebagai 3.0.0', () async {
      await reseed(null);
      await install.migrate(currency: null);

      final backup = await install.open(exportBackupV3);

      expect(backup.currency, CurrencyCode.idr);
      expect(backup.legacyCurrency, isNull);
    });
  });

  test('log tidak memuat nama, deskripsi, atau nominal', () async {
    await reseed((s) => _seed(s, amount: 7654321.5));
    app_logger.talker.cleanHistory();

    await _failure(install.migrate(approve: false));
    await _failure(install.migrate(currency: null));
    await install.migrate();

    final log = app_logger.talker.history
        .map((e) => e.generateTextMessage())
        .join('\n');
    expect(log, contains('Migrasi data'));
    for (final secret in [..._secrets, '7654321', '1000000', '500000']) {
      expect(log, isNot(contains(secret)));
    }
  });

  group('impor yang gagal tidak mengubah apa pun', () {
    test('backup lama tanpa mata uang atau tanpa persetujuan', () async {
      await install.migrate();
      final before = await install.dump();
      final fractional = BackupData.fromJson({
        'version': '2.0.0',
        'createdAt': '2026-01-01T00:00:00.000',
        'appName': 'Ikuyo Finance',
        'currency': {'code': 'idr', 'decimalDigits': 0},
        'categories': <Object>[],
        'assets': [
          {
            'ulid': 'a',
            'name': 'x',
            'type': 0,
            'balance': 1.5,
            'createdAt': '2026-01-01T00:00:00.000',
            'updatedAt': '2026-01-01T00:00:00.000',
          },
        ],
        'transactions': <Object>[],
        'budgets': <Object>[],
      });

      await install.open((store) {
        expect(
          () => importLegacyBackup(store, fractional, roundingApproved: false),
          throwsA(isA<MigrationException>()),
        );
        expect(
          () => importLegacyBackup(
            store,
            BackupData.fromJson(fractional.toJson()..remove('currency')),
            roundingApproved: true,
          ),
          throwsA(anything),
        );
      });

      expect(await install.dump(), before);
    });

    test(
      'backup 3.0.0 dengan ID ganda, relasi asing, atau nilai salah',
      () async {
        await install.migrate();
        final before = await install.dump();
        final text = await install.open(
          (store) => exportBackupV3(store).toJsonString(),
        );

        for (final damage in <void Function(Map<String, dynamic>)>[
          (data) =>
              (data['assets'] as List).add((data['assets'] as List).first),
          (data) => (data['transactions'] as List).first['assetUlid'] = 'asing',
          (data) => (data['budgets'] as List).first['period'] = 99,
          (data) => (data['autoGroups'] as List).first.remove('startDate'),
        ]) {
          final json = jsonDecode(text) as Map<String, dynamic>;
          damage(json['data'] as Map<String, dynamic>);
          final broken = BackupV3.fromJsonString(jsonEncode(json));
          await install.open((store) {
            expect(() => importBackupV3(store, broken), throwsA(anything));
          });
          expect(await install.dump(), before);
        }
        expect(
          () => BackupV3.fromJsonString('{"version":"2.0.0"}'),
          throwsFormatException,
        );
      },
    );

    test(
      'data yang belum dimigrasi tidak bisa diekspor sebagai 3.0.0',
      () async {
        await install.open((store) {
          expect(() => exportBackupV3(store), throwsStateError);
        });
      },
    );
  });
}
