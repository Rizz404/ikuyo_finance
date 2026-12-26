// Mesin migrasi di atas semua data uji. Nilai harapan dihitung dari
// expected.json dan isi database sebelum migrasi, bukan dari kode konversi.
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/id/entity_id.dart';
import 'package:ikuyo_finance/features/backup/models/backup_data.dart';
import 'package:ikuyo_finance/features/backup/models/backup_v3.dart';
import 'package:ikuyo_finance/features/backup/services/backup_v3_store.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_migration.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_version_file.dart';
import 'package:ikuyo_finance/features/data_migration/services/legacy_converter.dart';

import '../../support/migration_dump.dart';
import '../../support/migration_fixtures.dart';
import '../../support/migration_harness.dart';
import '../../support/test_logger.dart';

// * Kolom yang boleh berubah; kolom lain harus sama persis
const _mayChange = {
  'assets': {'ulid', 'openingBalanceMinor', 'currency'},
  'categories': {'ulid'},
  'transactions': {
    'ulid',
    'type',
    'transactionDate',
    'amountMinor',
    'occurredOn',
    'isAdjustment',
  },
  'budgets': {'ulid', 'amountLimitMinor', 'currency'},
  'autoGroups': {'ulid', 'effectiveFrom', 'missedPending', 'nextScheduledFor'},
  'autoItems': {
    'ulid',
    'transactionId',
    'assetId',
    'categoryId',
    'type',
    'amountMinor',
    'description',
    'isActive',
  },
  'autoLogs': {'ulid'},
};

/// Saldo format baru per ID aset
Map<String, int> _balances(Dump dump) => {
  for (final MapEntry(key: id, value: asset) in dump['assets']!.entries)
    if (asset['deletedAt'] == null)
      asset['ulid'] as String: dump['transactions']!.values
          .where((t) => t['assetId'] == id && t['deletedAt'] == null)
          .fold<int>(
            asset['openingBalanceMinor'] as int,
            (sum, t) =>
                sum + (t['type'] == 1 ? -1 : 1) * (t['amountMinor'] as int),
          ),
};

Map<String, int> _expectedBalances(MigrationFixture fixture, int scale) => {
  for (final a in fixture.expected['assets'] as List)
    (a['ulid'] as String).toUpperCase(): ((a['balance'] as num) * scale)
        .round(),
};

Map<String, int> _anomalies(List<DataIssue> issues) {
  int count(DataIssueKind kind, DataEntity entity) =>
      issues.where((i) => i.kind == kind && i.entity == entity).length;
  const tx = DataEntity.transaction;
  const budget = DataEntity.budget;
  const category = DataEntity.category;
  return {
    'transactionAmountNotPositive': count(DataIssueKind.amountNotPositive, tx),
    'transactionAssetMissing': count(DataIssueKind.missingAsset, tx),
    'transactionCategoryMissing': count(DataIssueKind.missingCategory, tx),
    'transactionKindMismatch': count(DataIssueKind.kindMismatch, tx),
    'transactionDescriptionOver500': count(
      DataIssueKind.descriptionTooLong,
      tx,
    ),
    'budgetCategoryMissing': count(DataIssueKind.missingCategory, budget),
    'budgetOnIncomeCategory': count(
      DataIssueKind.budgetOnIncomeCategory,
      budget,
    ),
    'budgetAmountNotPositive': count(DataIssueKind.amountNotPositive, budget),
    'budgetCustomWithoutDates': count(DataIssueKind.customWithoutDates, budget),
    'categoryTooDeep': count(DataIssueKind.categoryTooDeep, category),
    'categoryKindDiffersFromParent': count(
      DataIssueKind.kindDiffersFromParent,
      category,
    ),
    'categoryNameOver100': count(DataIssueKind.nameTooLong, category),
    'categoryColorInvalid': count(DataIssueKind.colorInvalid, category),
    'autoItemTemplateMissing': count(
      DataIssueKind.templateMissing,
      DataEntity.autoItem,
    ),
  };
}

void main() {
  setUpAll(bootstrapTestLogger);

  for (final fixture in migrationFixtures()) {
    group(fixture.name, () {
      final currency = currencyOf(fixture);
      final scale = pow(
        10,
        fixture.expected['currency'] == 'usd' ? 2 : 0,
      ).toInt();

      test('saldo, jumlah, isi per kolom, laporan, dan salinan', () async {
        final install = Install.fromFixture(fixture);
        addTearDown(install.delete);
        final before = await install.dump();

        final report = await install.migrate(
          preference: fixture.expected['currency'] as String,
          currency: currency,
        );
        final after = await install.dump();

        // * Saldo tiap aset sama dengan expected.json
        expect(_balances(after), _expectedBalances(fixture, scale));
        expect(report!.openingBalances, {
          for (final a in after['assets']!.values)
            a['ulid']: a['openingBalanceMinor'],
        });

        // * Tidak ada baris yang hilang atau bertambah
        final counts = fixture.expected['counts'] as Map<String, dynamic>;
        for (final MapEntry(:key, :value) in counts.entries) {
          expect(after[key], hasLength(value as int), reason: key);
        }

        // * Jadwal berikutnya tetap tanggal dan jam yang sama
        for (final g in after['autoGroups']!.values) {
          expect(
            g['nextScheduledFor'],
            g['nextExecutedAt'] == null
                ? isNull
                : (g['effectiveFrom'] as String),
          );
        }

        // * Hanya kolom di daftar resmi yang berubah
        for (final MapEntry(key: table, value: allowed) in _mayChange.entries) {
          expect(after[table]!.keys, before[table]!.keys, reason: table);
          for (final MapEntry(key: id, value: was) in before[table]!.entries) {
            final now = after[table]![id]!;
            expect(now['ulid'], toEntityId(was['ulid'] as String));
            expect(isEntityId(now['ulid'] as String), isTrue);
            for (final column in was.keys) {
              if (allowed.contains(column)) continue;
              expect(now[column], was[column], reason: '$table $id.$column');
            }
            // * Arah dan tanggal hanya diisi kalau tadinya kosong
            for (final column in ['type', 'transactionDate']) {
              if (table != 'transactions') continue;
              if (was[column] != null) {
                expect(now[column], was[column], reason: '$table $id.$column');
              } else {
                expect(now[column], isNotNull, reason: '$table $id.$column');
              }
            }
          }
        }
        expect(after['marker']!.values.single, {'currency': currency.name});
        expect(after['version']!.values.single, {
          'version': 1,
          'legacyCurrency': currency.name,
        });

        // * Masalah yang dilaporkan sama dengan data uji; nominal yang menjadi
        // * nol karena pembulatan ikut dilaporkan
        final roundedToZero = before['transactions']!.values.where((t) {
          final amount = t['amount'] as double;
          return amount > 0 && (amount * scale).round() == 0;
        }).length;
        final expected = {
          for (final key in _anomalies(const []).keys)
            key: (fixture.expected['anomalies'] as Map)[key] as int,
        };
        expected['transactionAmountNotPositive'] =
            expected['transactionAmountNotPositive']! + roundedToZero;
        expect(_anomalies(report.issues), expected);

        // * Nominal berdesimal berlebih semuanya dilaporkan
        bool excess(Object? value) {
          final scaled = (value! as double) * scale;
          return (scaled - scaled.round()).abs() > 1e-6;
        }

        expect(
          report.rounding
              .where((r) => r.entity == DataEntity.transaction)
              .length,
          before['transactions']!.values
              .where((t) => excess(t['amount']))
              .length,
        );

        // * Salinan sebelum migrasi berisi data lama
        expect(install.copyFiles, hasLength(1));
        final copy = Install.empty()..database.createSync();
        addTearDown(copy.delete);
        report.copy.copySync('${copy.database.path}/data.mdb');
        expect(await copy.dump(), before);
        expect(isDataMigrated(install.database), isTrue);

        // * Dijalankan lagi: tidak melakukan apa pun
        expect(await install.migrate(currency: null), isNull);
        expect(await install.dump(), after);
        expect(install.copyFiles, hasLength(1));
      });

      test(
        'dibatalkan berulang kali: salinan asli tidak pernah tertimpa',
        () async {
          final install = Install.fromFixture(fixture);
          addTearDown(install.delete);
          final original = File(
            '${fixture.directory.path}/db/data.mdb',
          ).readAsBytesSync();

          for (var i = 0; i < 3; i++) {
            await expectLater(
              install.migrate(currency: null),
              throwsA(isA<MigrationException>()),
            );
          }

          // * Pembukaan pertama menambah skema, jadi percobaan kedua boleh
          // * menyalin sekali lagi; setelah itu tidak bertambah
          expect(install.copyFiles.length, lessThanOrEqualTo(2));
          expect(
            install.copyFiles.map((f) => f.readAsBytesSync()),
            contains(equals(original)),
          );
          expect(isDataMigrated(install.database), isFalse);
        },
      );

      test('backup 3.0.0 bolak-balik', () async {
        final source = Install.fromFixture(fixture);
        final target = Install.empty();
        addTearDown(source.delete);
        addTearDown(target.delete);
        await source.migrate(
          preference: fixture.expected['currency'] as String,
          currency: currency,
        );
        final text = await source.open(
          (store) => exportBackupV3(store).toJsonString(),
        );

        // * Aplikasi lama gagal membacanya, bukan salah menafsirkan
        expect(
          () => BackupData.fromJsonString(text),
          throwsA(isA<TypeError>()),
        );
        await target.open(
          (store) => importBackupV3(store, BackupV3.fromJsonString(text)),
        );
        final again = await target.open((store) => exportBackupV3(store));
        expect(again.data, BackupV3.fromJsonString(text).data);
        expect(again.currency, currency);
        expect(again.legacyCurrency, currency);

        final counts = fixture.expected['counts'] as Map<String, dynamic>;
        for (final MapEntry(:key, :value) in counts.entries) {
          expect(again.data[key], hasLength(value as int), reason: key);
        }
        expect(
          _balances(await target.dump()),
          _expectedBalances(fixture, scale),
        );
      });

      test('backup.json lama terimpor dengan saldo yang sama', () async {
        final install = Install.empty();
        addTearDown(install.delete);
        final json = fixture.backup;
        var data = BackupData.fromJson(json);
        data = data.withCurrency(BackupCurrency.of(currency));

        await install.open((store) {
          importLegacyBackup(store, data, roundingApproved: true);
        });
        final after = await install.dump();

        expect(_balances(after), _expectedBalances(fixture, scale));
        // * Data tanpa relasi memang tidak ada di file backup lama
        final missing = {
          for (final MapEntry(:key, :value)
              in (fixture.expected['counts'] as Map<String, dynamic>).entries)
            if ((value as int) != (json[key] as List).length)
              key: value - (json[key] as List).length,
        };
        expect(
          missing,
          fixture.name.endsWith('edge-idr')
              ? {'transactions': 1, 'budgets': 1, 'autoItems': 1}
              : isEmpty,
        );
        for (final MapEntry(:key, :value)
            in (fixture.expected['counts'] as Map<String, dynamic>).entries) {
          expect(after[key], hasLength((value as int) - (missing[key] ?? 0)));
        }
      });

      test('konfirmasi mata uang sesuai tabel rencana', () async {
        final install = Install.fromFixture(fixture);
        addTearDown(install.delete);
        final preview = await install.open(
          (store) =>
              previewLegacyData(store, fixture.expected['currency'] as String),
        );

        // * edge-idr punya nominal berdesimal, jadi IDR tidak dipilihkan
        final unsure = fixture.name.endsWith('edge-idr');
        expect(preview.preselected, unsure ? null : currency);
        expect(preview.warnFractional, unsure);
        expect(preview.balanceSamples, isNotEmpty);
        expect(preview.amountSamples, isNotEmpty);
      });
    });
  }
}
