import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/backup/models/backup_data.dart';
import 'package:ikuyo_finance/features/backup/models/backup_v3.dart';
import 'package:ikuyo_finance/features/backup/repositories/backup_repository_impl.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';

import '../../../support/objectbox_test_store.dart';
import '../../../support/test_logger.dart';

// * F3: backup wajib membawa mata uang dasar; fixture menyatakannya eksplisit
final _idr = BackupCurrency.of(CurrencyCode.idr);

Map<String, Map<String, dynamic>> _byId(BackupV3 backup, String table) => {
  for (final row in backup.data[table]!) row['ulid'] as String: row,
};

void main() {
  setUpAll(bootstrapTestLogger);

  late ObjectBoxTestStore testStore;
  late BackupRepositoryImpl repository;

  setUp(() async {
    testStore = await ObjectBoxTestStore.open();
    repository = BackupRepositoryImpl(testStore.storage);
    CurrencyMigrationService(
      testStore.storage,
    ).markStoredCurrency(CurrencyCode.idr);
  });

  tearDown(() => testStore.close());

  Future<BackupV3> export() async => (await repository.exportData().run())
      .getOrElse((f) => throw Exception(f.message))
      .data!;

  group('exportData', () {
    test('returns an empty backup when the store has no data', () async {
      final data = await export();

      for (final table in BackupV3.tables) {
        expect(data.data[table], isEmpty, reason: table);
      }
      expect(data.totalItems, 0);
      expect(data.toJson()['appName'], 'Ikuyo Finance');
      expect(data.toJson()['version'], BackupV3.version);
    });

    test(
      'exports categories and resolves parent relations to parentUlid',
      () async {
        final parent = Category(name: 'Food', type: CategoryType.expense.index);
        testStore.storage.box<Category>().put(parent);
        final child = Category(name: 'Snacks', type: CategoryType.expense.index)
          ..parent.target = parent;
        testStore.storage.box<Category>().put(child);

        final categories = _byId(await export(), 'categories');

        expect(categories, hasLength(2));
        expect(categories[child.ulid]!['parentUlid'], parent.ulid);
        expect(categories[parent.ulid]!['parentUlid'], isNull);
      },
    );

    test('exports assets, transactions and budgets with relation ulids '
        'resolved', () async {
      final asset = Asset(
        name: 'Cash',
        type: AssetType.cash.index,
        openingBalanceMinor: 500,
        currency: 'idr',
      );
      testStore.storage.box<Asset>().put(asset);
      final category = Category(
        name: 'Salary',
        type: CategoryType.income.index,
      );
      testStore.storage.box<Category>().put(category);

      final transaction = Transaction(amountMinor: 1000)
        ..asset.target = asset
        ..category.target = category;
      testStore.storage.box<Transaction>().put(transaction);

      final budget = Budget(amountLimitMinor: 2000, currency: 'idr')
        ..category.target = category;
      testStore.storage.box<Budget>().put(budget);

      final data = await export();

      expect(data.data['assets']!.single['ulid'], asset.ulid);
      expect(data.data['assets']!.single['openingBalanceMinor'], 500);
      final saved = data.data['transactions']!.single;
      expect(saved['amountMinor'], 1000);
      expect(saved['assetUlid'], asset.ulid);
      expect(saved['categoryUlid'], category.ulid);
      expect(data.data['budgets']!.single['categoryUlid'], category.ulid);
    });

    // * 3.0.0 wajib memuat data tanpa relasi (docs/rencana-tahap-4.md)
    test('keeps rows whose relations are missing', () async {
      testStore.storage.box<Transaction>().put(Transaction(amountMinor: 500));
      testStore.storage.box<Budget>().put(
        Budget(amountLimitMinor: 100, currency: 'idr'),
      );
      testStore.storage.box<AutoTransactionItem>().put(
        AutoTransactionItem(isActive: false),
      );
      testStore.storage.box<AutoTransactionLog>().put(
        AutoTransactionLog(
          scheduledAt: DateTime(2026, 1, 1),
          executedAt: DateTime(2026, 1, 1),
        ),
      );

      final data = await export();

      expect(data.data['transactions']!.single['assetUlid'], isNull);
      expect(data.data['budgets']!.single['categoryUlid'], isNull);
      expect(data.data['autoItems']!.single['groupUlid'], isNull);
      expect(data.data['autoLogs']!.single['groupUlid'], isNull);
    });

    test('fails when the store is already closed', () async {
      testStore.close();

      final result = await repository.exportData().run();

      expect(result.isLeft(), isTrue);
    });
  });

  group('importData', () {
    test('wipes existing data before importing the new snapshot', () async {
      testStore.storage.box<Category>().put(
        Category(name: 'Stale', type: CategoryType.expense.index),
      );
      final now = DateTime.now();

      final backupData = BackupData(
        version: '1.0.0',
        createdAt: now,
        appName: 'Ikuyo Finance',
        currency: _idr,
        categories: [
          CategoryBackup(
            ulid: 'cat-1',
            name: 'Food',
            type: CategoryType.expense.index,
            createdAt: now,
            updatedAt: now,
          ),
        ],
        assets: const [],
        transactions: const [],
        budgets: const [],
      );

      final result = await repository.importData(backupData).run();

      expect(result.isRight(), isTrue);
      final categories = testStore.storage.box<Category>().getAll();
      expect(categories, hasLength(1));
      expect(categories.single.ulid, 'CAT-1');
    });

    test(
      'reconstructs category parent relations from parentUlid (two-pass)',
      () async {
        final now = DateTime.now();
        final backupData = BackupData(
          version: '1.0.0',
          createdAt: now,
          appName: 'Ikuyo Finance',
          currency: _idr,
          categories: [
            CategoryBackup(
              ulid: 'root',
              name: 'Food',
              type: CategoryType.expense.index,
              createdAt: now,
              updatedAt: now,
            ),
            CategoryBackup(
              ulid: 'child',
              parentUlid: 'root',
              name: 'Snacks',
              type: CategoryType.expense.index,
              createdAt: now,
              updatedAt: now,
            ),
          ],
          assets: const [],
          transactions: const [],
          budgets: const [],
        );

        final result = await repository.importData(backupData).run();

        expect(result.isRight(), isTrue);
        final categories = testStore.storage.box<Category>().getAll();
        final child = categories.firstWhere((c) => c.ulid == 'CHILD');
        expect(child.parent.target?.ulid, 'ROOT');
      },
    );

    test(
      'imports assets, transactions and budgets and rewires relations',
      () async {
        final now = DateTime.now();
        final backupData = BackupData(
          version: '1.0.0',
          createdAt: now,
          appName: 'Ikuyo Finance',
          currency: _idr,
          categories: [
            CategoryBackup(
              ulid: 'cat-1',
              name: 'Salary',
              type: CategoryType.income.index,
              createdAt: now,
              updatedAt: now,
            ),
          ],
          assets: [
            AssetBackup(
              ulid: 'asset-1',
              name: 'Cash',
              type: AssetType.cash.index,
              balance: 100,
              createdAt: now,
              updatedAt: now,
            ),
          ],
          transactions: [
            TransactionBackup(
              ulid: 'txn-1',
              assetUlid: 'asset-1',
              categoryUlid: 'cat-1',
              amount: 50,
              createdAt: now,
              updatedAt: now,
            ),
          ],
          budgets: [
            BudgetBackup(
              ulid: 'budget-1',
              categoryUlid: 'cat-1',
              amountLimit: 200,
              period: 0,
              createdAt: now,
              updatedAt: now,
            ),
          ],
        );

        final result = await repository.importData(backupData).run();

        expect(result.isRight(), isTrue);
        final transaction = testStore.storage
            .box<Transaction>()
            .getAll()
            .firstWhere((t) => t.ulid == 'TXN-1');
        expect(transaction.asset.target?.ulid, 'ASSET-1');
        expect(transaction.category.target?.ulid, 'CAT-1');
        final budget = testStore.storage.box<Budget>().getAll().firstWhere(
          (b) => b.ulid == 'BUDGET-1',
        );
        expect(budget.category.target?.ulid, 'CAT-1');
      },
    );

    // * R06/BKSEC-6: referensi yatim kini ditolak (sebelumnya dilewati diam-diam)
    test(
      'rejects transactions referencing an asset ulid absent from the backup',
      () async {
        final now = DateTime.now();
        final backupData = BackupData(
          version: '1.0.0',
          createdAt: now,
          appName: 'Ikuyo Finance',
          currency: _idr,
          categories: const [],
          assets: const [],
          transactions: [
            TransactionBackup(
              ulid: 'txn-1',
              assetUlid: 'missing-asset',
              amount: 10,
              createdAt: now,
              updatedAt: now,
            ),
          ],
          budgets: const [],
        );

        final result = await repository.importData(backupData).run();

        expect(result.isLeft(), isTrue);
        expect(testStore.storage.box<Transaction>().getAll(), isEmpty);
      },
    );

    test(
      'rejects budgets referencing a category ulid absent from the backup',
      () async {
        final now = DateTime.now();
        final backupData = BackupData(
          version: '1.0.0',
          createdAt: now,
          appName: 'Ikuyo Finance',
          currency: _idr,
          categories: const [],
          assets: const [],
          transactions: const [],
          budgets: [
            BudgetBackup(
              ulid: 'budget-1',
              categoryUlid: 'missing-category',
              amountLimit: 100,
              period: 0,
              createdAt: now,
              updatedAt: now,
            ),
          ],
        );

        final result = await repository.importData(backupData).run();

        expect(result.isLeft(), isTrue);
        expect(testStore.storage.box<Budget>().getAll(), isEmpty);
      },
    );

    test(
      'rejects auto items referencing a group or transaction ulid absent from the backup',
      () async {
        final now = DateTime.now();
        final backupData = BackupData(
          version: '1.0.0',
          createdAt: now,
          appName: 'Ikuyo Finance',
          currency: _idr,
          categories: const [],
          assets: const [],
          transactions: const [],
          budgets: const [],
          autoGroups: [
            AutoGroupBackup(
              ulid: 'group-1',
              name: 'Rent',
              isActive: true,
              isPaused: false,
              frequency: 0,
              scheduleHour: 8,
              scheduleMinute: 0,
              intervalDays: 1,
              activeDaysMask: 0,
              startDate: now,
              createdAt: now,
              updatedAt: now,
            ),
          ],
          autoItems: [
            AutoItemBackup(
              ulid: 'item-1',
              groupUlid: 'group-1',
              transactionUlid: 'missing-txn',
              isActive: true,
              sortOrder: 0,
              createdAt: now,
              updatedAt: now,
            ),
            AutoItemBackup(
              ulid: 'item-2',
              groupUlid: 'missing-group',
              transactionUlid: 'missing-txn',
              isActive: true,
              sortOrder: 0,
              createdAt: now,
              updatedAt: now,
            ),
          ],
        );

        final result = await repository.importData(backupData).run();

        expect(result.isLeft(), isTrue);
        expect(testStore.storage.box<AutoTransactionItem>().getAll(), isEmpty);
        // * Ditolak sebelum menulis apa pun: grup valid pun tidak diimpor
        expect(testStore.storage.box<AutoTransactionGroup>().getAll(), isEmpty);
      },
    );

    test(
      'rejects auto logs referencing a group ulid absent from the backup',
      () async {
        final now = DateTime.now();
        final backupData = BackupData(
          version: '1.0.0',
          createdAt: now,
          appName: 'Ikuyo Finance',
          currency: _idr,
          categories: const [],
          assets: const [],
          transactions: const [],
          budgets: const [],
          autoLogs: [
            AutoLogBackup(
              ulid: 'log-1',
              groupUlid: 'missing-group',
              scheduledAt: now,
              executedAt: now,
              status: 0,
              successCount: 0,
              failureCount: 0,
              createdAt: now,
              updatedAt: now,
            ),
          ],
        );

        final result = await repository.importData(backupData).run();

        expect(result.isLeft(), isTrue);
        expect(testStore.storage.box<AutoTransactionLog>().getAll(), isEmpty);
      },
    );

    test(
      'fails when the backup data contains duplicate category ulids',
      () async {
        final now = DateTime.now();
        final backupData = BackupData(
          version: '1.0.0',
          createdAt: now,
          appName: 'Ikuyo Finance',
          currency: _idr,
          categories: [
            CategoryBackup(
              ulid: 'dup',
              name: 'A',
              type: CategoryType.expense.index,
              createdAt: now,
              updatedAt: now,
            ),
            CategoryBackup(
              ulid: 'dup',
              name: 'B',
              type: CategoryType.expense.index,
              createdAt: now,
              updatedAt: now,
            ),
          ],
          assets: const [],
          transactions: const [],
          budgets: const [],
        );

        final result = await repository.importData(backupData).run();

        expect(result.isLeft(), isTrue);
      },
    );

    test('fails when the store is already closed', () async {
      testStore.close();

      final result = await repository
          .importData(
            BackupData(
              version: '1.0.0',
              createdAt: DateTime.now(),
              appName: 'Ikuyo Finance',
              currency: _idr,
              categories: const [],
              assets: const [],
              transactions: const [],
              budgets: const [],
            ),
          )
          .run();

      expect(result.isLeft(), isTrue);
    });
  });

  group('getDataSummary', () {
    test(
      'returns zero counts for every entity when the store is empty',
      () async {
        final result = await repository.getDataSummary().run();

        final summary = result.getOrElse((_) => throw Exception()).data!;
        expect(summary['categories'], 0);
        expect(summary['assets'], 0);
        expect(summary['transactions'], 0);
        expect(summary['budgets'], 0);
        expect(summary['autoGroups'], 0);
        expect(summary['autoItems'], 0);
        expect(summary['autoLogs'], 0);
      },
    );

    test(
      'returns the correct count per entity type after seeding data',
      () async {
        final asset = Asset(name: 'Cash', type: AssetType.cash.index);
        testStore.storage.box<Asset>().put(asset);
        final category = Category(
          name: 'Food',
          type: CategoryType.expense.index,
        );
        testStore.storage.box<Category>().put(category);
        testStore.storage.box<Category>().put(
          Category(name: 'Transport', type: CategoryType.expense.index),
        );
        testStore.storage.box<Transaction>().put(
          Transaction(amount: 10)..asset.target = asset,
        );

        final result = await repository.getDataSummary().run();

        final summary = result.getOrElse((_) => throw Exception()).data!;
        expect(summary['categories'], 2);
        expect(summary['assets'], 1);
        expect(summary['transactions'], 1);
        expect(summary['budgets'], 0);
      },
    );

    test('fails when the store is already closed', () async {
      testStore.close();

      final result = await repository.getDataSummary().run();

      expect(result.isLeft(), isTrue);
    });
  });

  group('export -> import round trip', () {
    test('reproduces equivalent data on a fresh store', () async {
      final parent = Category(name: 'Food', type: CategoryType.expense.index);
      testStore.storage.box<Category>().put(parent);
      final child = Category(name: 'Snacks', type: CategoryType.expense.index)
        ..parent.target = parent;
      testStore.storage.box<Category>().put(child);

      final asset = Asset(
        name: 'Cash',
        type: AssetType.cash.index,
        openingBalanceMinor: 250,
        currency: 'idr',
      );
      testStore.storage.box<Asset>().put(asset);

      final transaction =
          Transaction(
              amountMinor: 75,
              type: CategoryType.expense.index,
              transactionDate: DateTime(2026, 2, 1),
              occurredOn: '2026-02-01',
              isAdjustment: false,
            )
            ..asset.target = asset
            ..category.target = child;
      testStore.storage.box<Transaction>().put(transaction);

      final budget = Budget(amountLimitMinor: 300, currency: 'idr')
        ..category.target = child;
      testStore.storage.box<Budget>().put(budget);

      final group = AutoTransactionGroup(
        name: 'Rent',
        startDate: DateTime(2026, 1, 1),
        effectiveFrom: '2026-01-01T08:00',
      );
      testStore.storage.box<AutoTransactionGroup>().put(group);

      final item = AutoTransactionItem()
        ..group.target = group
        ..copyTemplate(transaction);
      testStore.storage.box<AutoTransactionItem>().put(item);

      final log = AutoTransactionLog(
        scheduledAt: DateTime(2026, 2, 1),
        executedAt: DateTime(2026, 2, 1),
      )..group.target = group;
      testStore.storage.box<AutoTransactionLog>().put(log);

      // * F3: nominal store sumber tercatat dalam IDR (penanda DB)
      CurrencyMigrationService(
        testStore.storage,
      ).markStoredCurrency(CurrencyCode.idr);

      final backup = await export();
      expect(backup.currency, CurrencyCode.idr);

      final targetStore = await ObjectBoxTestStore.open();
      try {
        final target = BackupRepositoryImpl(targetStore.storage);
        final imported = await target.importData(backup).run();
        expect(imported.isRight(), isTrue);

        final again = (await target.exportData().run())
            .getOrElse((f) => throw Exception(f.message))
            .data!;
        expect(again.data, backup.data);

        final childCategory = targetStore.storage
            .box<Category>()
            .getAll()
            .firstWhere((c) => c.ulid == child.ulid);
        expect(childCategory.parent.target?.ulid, parent.ulid);
      } finally {
        targetStore.close();
      }
    });
  });
}
