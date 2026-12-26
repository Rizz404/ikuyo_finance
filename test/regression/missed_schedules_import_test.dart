// Data lama yang diimpor atau dipulihkan: jadwal yang tertinggal lebih dari
// 7 hari ditanyakan seperti setelah migrasi, bukan dilewati diam-diam.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/backup/models/backup_data.dart';
import 'package:ikuyo_finance/features/backup/repositories/backup_repository_impl.dart';
import 'package:ikuyo_finance/features/backup/services/backup_v3_store.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_restore.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

import '../support/legacy_backup.dart';
import '../support/migration_harness.dart';
import '../support/objectbox_test_store.dart';
import '../support/recurring_group.dart';
import '../support/test_logger.dart';

BackupData _legacyBackup(Store store) => BackupData(
  version: '2.0.0',
  createdAt: day(-20),
  appName: 'Ikuyo Finance',
  currency: BackupCurrency.of(CurrencyCode.idr),
  categories: [
    for (final e in store.box<Category>().getAll()) legacyCategory(e),
  ],
  assets: [for (final e in store.box<Asset>().getAll()) legacyAsset(e)],
  transactions: [
    for (final e in store.box<Transaction>().getAll()) legacyTransaction(e),
  ],
  budgets: const [],
  autoGroups: [
    for (final e in store.box<AutoTransactionGroup>().getAll())
      legacyAutoGroup(e),
  ],
  autoItems: [
    for (final e in store.box<AutoTransactionItem>().getAll())
      legacyAutoItem(e),
  ],
);

void main() {
  setUpAll(bootstrapTestLogger);

  group('impor', () {
    late ObjectBoxTestStore db;
    setUp(() async => db = await ObjectBoxTestStore.open());
    tearDown(() => db.close());

    void expectWaiting() {
      expect(onlyGroup(db.storage).missedPending, isTrue);
      expect(onlyGroup(db.storage).nextExecutedAt, day(-20));
      expect(db.storage.box<AutoTransactionLog>().count(), 0);
    }

    test('backup 3.0.0', () async {
      seedDaily(db.storage.store, next: -20);
      final backup = exportBackupV3(db.storage.store);

      final result = await BackupRepositoryImpl(
        db.storage,
      ).importData(backup).run();
      await schedulerOf(db.storage).runPendingExecutions();

      expect(result.isRight(), isTrue);
      expectWaiting();
    });

    test('backup 2.x', () async {
      final old = await Install.seeded((s) => seedLegacyDaily(s, next: -20));
      addTearDown(old.delete);

      final result = await BackupRepositoryImpl(
        db.storage,
      ).importData(await old.open(_legacyBackup)).run();
      await schedulerOf(db.storage).runPendingExecutions();

      expect(result.isRight(), isTrue);
      expectWaiting();
    });

    test('scheduler yang sedang berjalan ikut berhenti', () async {
      seedDaily(db.storage.store, next: -20);
      final backup = exportBackupV3(db.storage.store);

      await schedulerOf(
        db.storage,
        BeforeCommit(
          db.storage,
          () => importBackupV3(db.storage.store, backup),
        ),
      ).runPendingExecutions();

      expectWaiting();
    });
  });

  test('salinan format baru yang dipulihkan', () async {
    final install = await Install.seeded((s) => seedLegacyDaily(s, next: -20));
    addTearDown(install.delete);
    await install.migrate();
    // * Disalin sebelum jadwalnya terlewat, jadi belum bertanda
    await install.open((s) {
      final box = s.box<AutoTransactionGroup>();
      box.put(box.getAll().single..missedPending = null);
    });
    final copy = File(
      '${install.database.path}/data.mdb',
    ).copySync('${install.root.path}/salinan.mdb');
    await restoreDatabase(
      database: install.database,
      copies: install.copies,
      copy: copy,
    );

    expect(await install.migrate(currency: null), isNull);

    final group = (await install.dump())['autoGroups']!.values.single;
    expect(group['missedPending'], isTrue);
  });
}
