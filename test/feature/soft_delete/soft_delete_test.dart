// Penanda hapus: data terhapus tidak boleh muncul, dihitung, atau dipakai di
// mana pun. Satu test per tempat yang membaca, menghitung, atau menghapus data.
import 'dart:io';

import 'package:excel_community/excel_community.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/asset/models/get_assets_params.dart';
import 'package:ikuyo_finance/features/asset/models/update_asset_params.dart';
import 'package:ikuyo_finance/features/asset/repositories/asset_repository_impl.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_frequency.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/create_auto_group_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/create_auto_item_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/update_auto_group_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/update_auto_item_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/repositories/auto_transaction_repository_impl.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_notification_service.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_scheduler.dart';
import 'package:ikuyo_finance/features/backup/models/backup_v3.dart';
import 'package:ikuyo_finance/features/backup/repositories/backup_repository_impl.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/budget/models/create_budget_params.dart';
import 'package:ikuyo_finance/features/budget/models/get_budgets_params.dart';
import 'package:ikuyo_finance/features/budget/models/update_budget_params.dart';
import 'package:ikuyo_finance/features/budget/repositories/budget_repository_impl.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/category/models/create_category_params.dart';
import 'package:ikuyo_finance/features/category/models/get_categories_params.dart';
import 'package:ikuyo_finance/features/category/models/update_category_params.dart';
import 'package:ikuyo_finance/features/category/repositories/category_repository_impl.dart';
import 'package:ikuyo_finance/features/data_check/services/data_inspector.dart';
import 'package:ikuyo_finance/features/export/models/export_params.dart';
import 'package:ikuyo_finance/features/export/repositories/export_repository_impl.dart';
import 'package:ikuyo_finance/features/statistic/models/get_statistic_params.dart';
import 'package:ikuyo_finance/features/transaction/models/create_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/models/get_transactions_params.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/models/update_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/repositories/transaction_repository_impl.dart';

import '../../support/fake_app_file_storage.dart';
import '../../support/objectbox_test_store.dart';
import '../../support/test_logger.dart';
import '../../support/money.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_item_template.dart';
import '../../support/item_template.dart';

class _FakeNotif extends Fake implements AutoTransactionNotificationService {
  @override
  Future<void> showExecutionResult(
    AutoTransactionGroup group,
    int success,
    int failure,
    int skipped,
  ) async {}
}

void main() {
  setUpAll(bootstrapTestLogger);

  late ObjectBoxTestStore store;
  late AssetRepositoryImpl assets;
  late CategoryRepositoryImpl categories;
  late TransactionRepositoryImpl transactions;
  late BudgetRepositoryImpl budgets;
  late AutoTransactionRepositoryImpl autos;
  late Asset asset;
  late Category food;

  setUp(() async {
    store = await ObjectBoxTestStore.open();
    final files = FakeAppFileStorage();
    assets = AssetRepositoryImpl(store.storage, files);
    categories = CategoryRepositoryImpl(store.storage, files);
    transactions = TransactionRepositoryImpl(store.storage);
    budgets = BudgetRepositoryImpl(store.storage);
    autos = AutoTransactionRepositoryImpl(store.storage);
    asset = Asset(
      name: 'Cash',
      type: AssetType.cash.index,
      openingBalanceMinor: 1000,
      currency: 'idr',
    );
    food = Category(name: 'Food', type: CategoryType.expense.index);
    store.storage.box<Asset>().put(asset);
    store.storage.box<Category>().put(food);
    CurrencyMigrationService(
      store.storage,
    ).markStoredCurrency(CurrencyCode.idr);
  });
  tearDown(() => store.close());

  T get<T>(int id) => store.storage.box<T>().get(id) as T;

  Future<Transaction> addTx({
    double amount = 100,
    String? description,
    Category? category,
  }) async =>
      (await transactions
              .createTransaction(
                CreateTransactionParams(
                  assetUlid: asset.ulid,
                  categoryUlid: (category ?? food).ulid,
                  amount: amount,
                  description: description,
                  transactionDate: DateTime.now(),
                ),
              )
              .run())
          .getOrElse((f) => throw Exception(f.message))
          .data!;

  Future<Transaction> deletedTx({String description = 'Hapus'}) async {
    final t = await addTx(description: description);
    await transactions.deleteTransaction(ulid: t.ulid).run();
    return get<Transaction>(t.id);
  }

  Category deletedCategory(String name, {Category? parent}) {
    final c = Category(
      name: name,
      type: CategoryType.expense.index,
      deletedAt: DateTime.now(),
    )..parent.target = parent;
    store.storage.box<Category>().put(c);
    return c;
  }

  Asset deletedAsset() {
    final a = Asset(
      name: 'Lama',
      type: AssetType.cash.index,
      openingBalanceMinor: 5,
      currency: 'idr',
      deletedAt: DateTime.now(),
    );
    store.storage.box<Asset>().put(a);
    return a;
  }

  group('transaksi', () {
    test(
      'hapus memberi penanda dan mengembalikan saldo seperti dulu',
      () async {
        final t = await addTx();
        expect(balanceOf(store.storage, asset), 900);

        final result = await transactions.deleteTransaction(ulid: t.ulid).run();

        expect(result.isRight(), isTrue);
        expect(balanceOf(store.storage, asset), 1000);
        expect(get<Transaction>(t.id).deletedAt, isNotNull);
      },
    );

    test('hapus dua kali tidak mengembalikan saldo dua kali', () async {
      final t = await deletedTx();
      final again = await transactions.deleteTransaction(ulid: t.ulid).run();

      expect(again.isLeft(), isTrue);
      expect(balanceOf(store.storage, asset), 1000);
    });

    test('tidak muncul di daftar, pencarian, dan filter', () async {
      await deletedTx(description: 'Kopi');
      final live = await addTx(description: 'Kopi susu');

      for (final params in [
        const GetTransactionsParams(),
        const GetTransactionsParams(searchQuery: 'Kopi'),
        GetTransactionsParams(assetUlid: asset.ulid),
        GetTransactionsParams(categoryUlid: food.ulid),
        const GetTransactionsParams(minAmount: 1),
      ]) {
        final list = (await transactions.getTransactions(params).run())
            .getOrElse((f) => throw Exception(f.message))
            .data!;
        expect(list.map((t) => t.ulid), [live.ulid]);
      }
    });

    test('tidak bisa diambil atau diubah', () async {
      final t = await deletedTx();

      final byId = await transactions.getTransactionById(ulid: t.ulid).run();
      final update = await transactions
          .updateTransaction(UpdateTransactionParams(ulid: t.ulid, amount: 500))
          .run();

      expect(byId.isLeft(), isTrue);
      expect(update.isLeft(), isTrue);
      expect(balanceOf(store.storage, asset), 1000);
    });

    test('tidak masuk statistik', () async {
      await deletedTx();
      await addTx(amount: 40);
      final now = DateTime.now();

      final summary =
          (await transactions
                  .getStatisticSummary(
                    GetStatisticParams(
                      startDate: now.subtract(const Duration(days: 1)),
                      endDate: now.add(const Duration(days: 1)),
                    ),
                  )
                  .run())
              .getOrElse((f) => throw Exception(f.message))
              .data!;

      expect(summary.totalExpense, 40);
    });

    test(
      'aset dan kategori terhapus tidak bisa dipakai transaksi baru',
      () async {
        final oldAsset = deletedAsset();
        final oldCategory = deletedCategory('Lama');

        final onAsset = await transactions
            .createTransaction(
              CreateTransactionParams(assetUlid: oldAsset.ulid, amount: 1),
            )
            .run();
        final onCategory = await transactions
            .createTransaction(
              CreateTransactionParams(
                assetUlid: asset.ulid,
                categoryUlid: oldCategory.ulid,
                amount: 1,
              ),
            )
            .run();
        final bulk = transactions.createManyTransactionsSync([
          CreateTransactionParams(assetUlid: oldAsset.ulid, amount: 1),
          CreateTransactionParams(
            assetUlid: asset.ulid,
            categoryUlid: oldCategory.ulid,
            amount: 1,
          ),
        ]);

        expect(onAsset.isLeft(), isTrue);
        expect(onCategory.isLeft(), isTrue);
        expect(bulk.failedTransactions, hasLength(2));
        expect(balanceOf(store.storage, asset), 1000);
      },
    );
  });

  group('aset', () {
    test(
      'hapus memberi penanda; tidak muncul, tidak bisa diambil atau diubah',
      () async {
        final old = Asset(
          name: 'Bank',
          type: AssetType.bank.index,
          openingBalanceMinor: 7,
          currency: 'idr',
        );
        store.storage.box<Asset>().put(old);
        await assets.deleteAsset(ulid: old.ulid).run();

        final list = (await assets.getAssets(const GetAssetsParams()).run())
            .getOrElse((f) => throw Exception(f.message))
            .data!;

        expect(get<Asset>(old.id).deletedAt, isNotNull);
        expect(list.map((a) => a.ulid), [asset.ulid]);
        expect(
          (await assets.getAssetById(ulid: old.ulid).run()).isLeft(),
          isTrue,
        );
        expect(
          (await assets
                  .updateAsset(UpdateAssetParams(ulid: old.ulid, name: 'x'))
                  .run())
              .isLeft(),
          isTrue,
        );
        expect(
          (await assets.deleteAsset(ulid: old.ulid).run()).isLeft(),
          isTrue,
        );
      },
    );

    test('transaksi terhapus tidak lagi menahan penghapusan aset', () async {
      await deletedTx();

      final result = await assets.deleteAsset(ulid: asset.ulid).run();

      expect(result.isRight(), isTrue);
    });
  });

  group('kategori', () {
    test('tidak muncul di daftar, pilihan induk, atau sebagai anak', () async {
      final gone = deletedCategory('Gone');
      deletedCategory('Gone child', parent: food);

      final list =
          (await categories.getCategories(const GetCategoriesParams()).run())
              .getOrElse((f) => throw Exception(f.message))
              .data!;
      final parents =
          (await categories
                  .getValidParentCategories(type: CategoryType.expense)
                  .run())
              .getOrElse((f) => throw Exception(f.message))
              .data!;
      final byParent =
          (await categories
                  .getCategories(GetCategoriesParams(parentUlid: gone.ulid))
                  .run())
              .getOrElse((f) => throw Exception(f.message))
              .data!;
      final hasChildren = (await categories.hasChildren(ulid: food.ulid).run())
          .getOrElse((f) => throw Exception(f.message))
          .data!;

      expect(list.map((c) => c.name), ['Food']);
      expect(parents.map((c) => c.name), ['Food']);
      expect(byParent, isEmpty);
      expect(hasChildren, isFalse);
    });

    test('tidak bisa diambil, diubah, dihapus lagi, atau jadi induk', () async {
      final gone = deletedCategory('Gone');

      expect(
        (await categories.getCategoryById(ulid: gone.ulid).run()).isLeft(),
        isTrue,
      );
      expect(
        (await categories
                .updateCategory(
                  UpdateCategoryParams(ulid: gone.ulid, name: 'x', type: null),
                )
                .run())
            .isLeft(),
        isTrue,
      );
      expect(
        (await categories.deleteCategory(ulid: gone.ulid).run()).isLeft(),
        isTrue,
      );
      expect(
        (await categories
                .createCategory(
                  CreateCategoryParams(
                    name: 'Child',
                    type: CategoryType.expense,
                    parentUlid: gone.ulid,
                  ),
                )
                .run())
            .isLeft(),
        isTrue,
      );
    });

    test(
      'anak, transaksi, dan anggaran terhapus tidak menahan penghapusan',
      () async {
        deletedCategory('Old child', parent: food);
        await deletedTx();
        store.storage.box<Budget>().put(
          Budget(amountLimitMinor: 1, deletedAt: DateTime.now())
            ..category.target = food,
        );

        final result = await categories.deleteCategory(ulid: food.ulid).run();

        expect(result.isRight(), isTrue);
        expect(get<Category>(food.id).deletedAt, isNotNull);
      },
    );

    test(
      'transaksi dan anggaran terhapus tidak mengunci jenis kategori',
      () async {
        await deletedTx();
        store.storage.box<Budget>().put(
          Budget(amountLimitMinor: 1, deletedAt: DateTime.now())
            ..category.target = food,
        );

        final result = await categories
            .updateCategory(
              UpdateCategoryParams(
                ulid: food.ulid,
                name: food.name,
                type: CategoryType.income,
              ),
            )
            .run();

        expect(result.isRight(), isTrue);
      },
    );
  });

  group('anggaran', () {
    Budget addBudget() {
      final b = Budget(amountLimitMinor: 100)..category.target = food;
      store.storage.box<Budget>().put(b);
      return b;
    }

    test('hapus memberi penanda; tidak muncul, diambil, atau diubah', () async {
      final b = addBudget();
      await budgets.deleteBudget(ulid: b.ulid).run();

      for (final params in [
        const GetBudgetsParams(),
        GetBudgetsParams(categoryUlid: food.ulid),
        const GetBudgetsParams(searchQuery: 'Food'),
      ]) {
        final list = (await budgets.getBudgets(params).run())
            .getOrElse((f) => throw Exception(f.message))
            .data!;
        expect(list, isEmpty);
      }
      expect(get<Budget>(b.id).deletedAt, isNotNull);
      expect(
        (await budgets.getBudgetById(ulid: b.ulid).run()).isLeft(),
        isTrue,
      );
      expect(
        (await budgets.getBudgetProgress(ulid: b.ulid).run()).isLeft(),
        isTrue,
      );
      expect(
        (await budgets
                .updateBudget(UpdateBudgetParams(ulid: b.ulid, amountLimit: 9))
                .run())
            .isLeft(),
        isTrue,
      );
      expect((await budgets.deleteBudget(ulid: b.ulid).run()).isLeft(), isTrue);
    });

    test(
      'realisasi tidak menghitung transaksi dan sub-kategori terhapus',
      () async {
        final child = deletedCategory('Old child', parent: food);
        final b = addBudget();
        await deletedTx();
        await addTx(amount: 30);
        store.storage.box<Transaction>().put(
          Transaction(amountMinor: 500, type: CategoryType.expense.index)
            ..asset.target = asset
            ..category.target = child,
        );

        final progress = (await budgets.getBudgetProgress(ulid: b.ulid).run())
            .getOrElse((f) => throw Exception(f.message))
            .data!;

        expect(progress.spentMinor, 30);
      },
    );

    test('tidak bisa dibuat pada kategori terhapus', () async {
      final gone = deletedCategory('Gone');

      final result = await budgets
          .createBudget(
            CreateBudgetParams(categoryUlid: gone.ulid, amountLimit: 1),
          )
          .run();

      expect(result.isLeft(), isTrue);
    });
  });

  group('transaksi otomatis', () {
    CreateAutoGroupParams groupParams(String name) => CreateAutoGroupParams(
      name: name,
      frequency: AutoScheduleFrequency.daily,
      scheduleHour: 8,
      scheduleMinute: 0,
      startDate: DateTime.now(),
    );

    Future<AutoTransactionGroup> addGroup([String name = 'G']) async =>
        (await autos.createGroup(groupParams(name)).run())
            .getOrElse((f) => throw Exception(f.message))
            .data!;

    Future<AutoTransactionItem> addItem(
      AutoTransactionGroup group,
      Transaction template,
    ) async =>
        (await autos
                .createItem(
                  CreateAutoItemParams(
                    groupUlid: group.ulid,
                    template: templateOf(template),
                    sortOrder: 0,
                  ),
                )
                .run())
            .getOrElse((f) => throw Exception(f.message))
            .data!;

    // * Jadwal hari ini, satu menit lalu, dan sudah berlaku sebelumnya
    void makeDue(AutoTransactionGroup group) {
      final at = DateTime.now().subtract(const Duration(minutes: 1));
      final stored = get<AutoTransactionGroup>(group.id)
        ..scheduleHour = at.hour
        ..scheduleMinute = at.minute
        ..nextExecutedAt = DateTime(
          at.year,
          at.month,
          at.day,
          at.hour,
          at.minute,
        )
        ..nextScheduledFor = null
        ..effectiveFrom = null;
      store.storage.box<AutoTransactionGroup>().put(stored);
    }

    Future<void> runScheduler() => AutoTransactionScheduler(
      repo: autos,
      transactionRepo: transactions,
      notifService: _FakeNotif(),
    ).runPendingExecutions();

    test(
      'grup terhapus: item ditandai, log dihapus, tidak muncul lagi',
      () async {
        final group = await addGroup();
        final item = await addItem(group, await addTx());
        store.storage.box<AutoTransactionLog>().put(
          AutoTransactionLog(
            scheduledAt: DateTime.now(),
            executedAt: DateTime.now(),
          )..group.target = group,
        );

        await autos.deleteGroup(ulid: group.ulid).run();

        expect(get<AutoTransactionGroup>(group.id).deletedAt, isNotNull);
        expect(get<AutoTransactionItem>(item.id).deletedAt, isNotNull);
        expect(store.storage.box<AutoTransactionLog>().count(), 0);
        final groups = (await autos.getGroups().run())
            .getOrElse((f) => throw Exception(f.message))
            .data!;
        expect(groups, isEmpty);
        expect(
          (await autos.getGroupByUlid(ulid: group.ulid).run()).isLeft(),
          isTrue,
        );
        expect(
          (await autos.getItemsByGroup(groupUlid: group.ulid).run()).isLeft(),
          isTrue,
        );
        expect(
          (await autos.getLogsByGroup(groupUlid: group.ulid).run()).isLeft(),
          isTrue,
        );
      },
    );

    test('grup terhapus tidak bisa diubah, dijeda, atau diaktifkan', () async {
      final group = await addGroup();
      await autos.deleteGroup(ulid: group.ulid).run();
      final ulid = group.ulid;

      final results = [
        await autos
            .updateGroup(UpdateAutoGroupParams(ulid: ulid, name: 'x'))
            .run(),
        await autos.pauseGroup(ulid: ulid).run(),
        await autos.resumeGroup(ulid: ulid).run(),
        await autos.toggleGroup(ulid: ulid, isActive: true).run(),
        await autos.deleteGroup(ulid: ulid).run(),
        await autos
            .createItem(
              CreateAutoItemParams(
                groupUlid: ulid,
                template: templateOf(await addTx()),
                sortOrder: 0,
              ),
            )
            .run(),
        await autos.reorderItems(groupUlid: ulid, orderedUlids: const []).run(),
        await autos
            .updateGroupAfterExecution(
              ulid: ulid,
              nextExecutedAt: DateTime.now(),
              lastExecutedAt: DateTime.now(),
              isActive: true,
            )
            .run(),
      ];

      expect(results.every((r) => r.isLeft()), isTrue);
      final claimed = await autos
          .claimTick(ulid: ulid, expected: null, next: DateTime.now())
          .run();
      expect(claimed.getOrElse((_) => true), isFalse);
      final committed = await autos
          .commitTick(
            ulid: ulid,
            expected: null,
            next: DateTime.now(),
            book: (_) => const [],
          )
          .run();
      expect(committed.getOrElse((_) => const []), isNull);
    });

    test('grup terhapus tidak dijalankan scheduler', () async {
      final group = await addGroup();
      await addItem(group, await addTx());
      await autos.deleteGroup(ulid: group.ulid).run();
      makeDue(group);

      await runScheduler();

      expect(store.storage.box<Transaction>().count(), 1);
      final pending = (await autos.getPendingGroups().run())
          .getOrElse((f) => throw Exception(f.message))
          .data!;
      expect(pending, isEmpty);
    });

    test(
      'grup terhapus tidak dihitung dalam batas 10 jadwal yang sama',
      () async {
        for (var i = 0; i < 10; i++) {
          await addGroup('G$i');
        }
        expect(
          (await autos.createGroup(groupParams('11')).run()).isLeft(),
          isTrue,
        );

        final first = (await autos.getGroups().run())
            .getOrElse((f) => throw Exception(f.message))
            .data!
            .first;
        await autos.deleteGroup(ulid: first.ulid).run();

        expect(
          (await autos.createGroup(groupParams('11')).run()).isRight(),
          isTrue,
        );
      },
    );

    test(
      'item terhapus: tidak muncul, diubah, dihitung, atau dijalankan',
      () async {
        final group = await addGroup();
        final template = await addTx(amount: 10);
        final item = await addItem(group, template);
        await autos.deleteItem(ulid: item.ulid).run();
        makeDue(group);

        await runScheduler();

        expect(get<AutoTransactionItem>(item.id).deletedAt, isNotNull);
        expect(store.storage.box<Transaction>().count(), 1);
        expect(get<AutoTransactionGroup>(group.id).liveItems, isEmpty);
        final items = (await autos.getItemsByGroup(groupUlid: group.ulid).run())
            .getOrElse((f) => throw Exception(f.message))
            .data!;
        expect(items, isEmpty);
        expect(
          (await autos
                  .updateItem(
                    UpdateAutoItemParams(ulid: item.ulid, isActive: true),
                  )
                  .run())
              .isLeft(),
          isTrue,
        );
        expect(
          (await autos.deleteItem(ulid: item.ulid).run()).isLeft(),
          isTrue,
        );
        for (var i = 0; i < 20; i++) {
          await addItem(group, template);
        }
      },
    );

    test('menghapus transaksi asal tidak memengaruhi item', () async {
      final group = await addGroup();
      final template = await addTx();
      final item = await addItem(group, template);
      await transactions.deleteTransaction(ulid: template.ulid).run();
      makeDue(group);

      await runScheduler();

      expect(get<AutoTransactionItem>(item.id).isComplete, isTrue);
      expect(store.storage.box<Transaction>().count(), 2);
      final gone = AutoItemTemplate(
        assetUlid: deletedAsset().ulid,
        type: CategoryType.expense,
        amountMinor: 10,
      );
      final noCategory = AutoItemTemplate(
        assetUlid: asset.ulid,
        categoryUlid: deletedCategory('Gone').ulid,
        type: CategoryType.expense,
        amountMinor: 10,
      );
      for (final template in [gone, noCategory]) {
        expect(
          (await autos
                  .createItem(
                    CreateAutoItemParams(
                      groupUlid: group.ulid,
                      template: template,
                      sortOrder: 1,
                    ),
                  )
                  .run())
              .isLeft(),
          isTrue,
        );
        expect(
          (await autos
                  .updateItem(
                    UpdateAutoItemParams(ulid: item.ulid, template: template),
                  )
                  .run())
              .isLeft(),
          isTrue,
        );
      }
    });
  });
  group('backup, ekspor, pemeriksa, dan hitungan', () {
    Future<void> deleteOneOfEach() async {
      await deletedTx();
      final gone = deletedCategory('Gone');
      deletedAsset();
      store.storage.box<Budget>().put(
        Budget(amountLimitMinor: -1, deletedAt: DateTime.now())
          ..category.target = gone,
      );
      final group = AutoTransactionGroup(
        name: '',
        startDate: DateTime.now(),
        deletedAt: DateTime.now(),
      );
      store.storage.box<AutoTransactionGroup>().put(group);
      store.storage.box<AutoTransactionItem>().put(
        AutoTransactionItem(deletedAt: DateTime.now())..group.target = group,
      );
    }

    // * 3.0.0 membawa baris terhapus beserta penandanya, supaya tidak hidup
    // * lagi saat diimpor
    test(
      'backup menandai data terhapus dan ringkasan tidak menghitungnya',
      () async {
        await deleteOneOfEach();
        final backup = BackupRepositoryImpl(store.storage);

        final data = (await backup.exportData().run())
            .getOrElse((f) => throw Exception(f.message))
            .data!;
        final summary = (await backup.getDataSummary().run())
            .getOrElse((f) => throw Exception(f.message))
            .data!;

        expect({for (final t in BackupV3.tables) t: data.count(t)}, summary);
        expect(data.totalItems, 2);
        expect(
          data.data['assets']!.where((a) => a['deletedAt'] != null),
          isNotEmpty,
        );
        expect(summary, {
          'categories': 1,
          'assets': 1,
          'transactions': 0,
          'budgets': 0,
          'autoGroups': 0,
          'autoItems': 0,
          'autoLogs': 0,
        });
      },
    );

    test('template terhapus tetap terhapus setelah diimpor', () async {
      final group = AutoTransactionGroup(
        name: 'G',
        startDate: DateTime(2026),
        effectiveFrom: '2026-01-01T08:00',
      );
      store.storage.box<AutoTransactionGroup>().put(group);
      final template = await deletedTx();
      store.storage.box<AutoTransactionItem>().put(
        AutoTransactionItem(isActive: false)
          ..group.target = group
          ..transaction.target = template,
      );
      final backup = BackupRepositoryImpl(store.storage);

      final data = (await backup.exportData().run())
          .getOrElse((f) => throw Exception(f.message))
          .data!;
      final restored = await backup.importData(data).run();

      expect(restored.isRight(), isTrue);
      final item = store.storage.box<AutoTransactionItem>().getAll().single;
      expect(item.legacyTemplate, isNull);
      expect(item.isComplete, isFalse);
    });

    test('filter dan file Excel tidak memuat data terhapus', () async {
      await deletedTx(description: 'JanganAda');
      await addTx(description: 'Ada');
      deletedCategory('Gone');
      deletedAsset();
      final export = ExportRepositoryImpl(store.storage);

      final filterAssets = (await export.getAssetsForFilter().run())
          .getOrElse((f) => throw Exception(f.message))
          .data!;
      final filterCategories = (await export.getCategoriesForFilter().run())
          .getOrElse((f) => throw Exception(f.message))
          .data!;
      final dir = Directory.systemTemp.createTempSync('ikuyo_export_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path =
          (await export
                  .exportToExcel(
                    params: const ExportParams(),
                    exportDirectory: dir.path,
                    labels: const {},
                    currencySymbol: 'Rp',
                  )
                  .run())
              .getOrElse((f) => throw Exception(f.message))
              .data!;
      final text = Excel.decodeBytes(File(path).readAsBytesSync()).tables.values
          .expand((sheet) => sheet.rows)
          .expand((row) => row)
          .map((cell) => '${cell?.value}')
          .join('|');

      expect(filterAssets.map((a) => a.ulid), [asset.ulid]);
      expect(filterCategories.map((c) => c.ulid), [food.ulid]);
      expect(text, contains('Ada'));
      expect(text, isNot(contains('JanganAda')));
      expect(text, isNot(contains('Gone')));
      expect(text, isNot(contains('Lama')));
    });

    test('pemeriksa data tidak menandai data terhapus', () async {
      await deleteOneOfEach();

      final report = inspectData(store.storage.store);

      expect(report.issues, isEmpty);
      expect(report.lowercaseTransactionIds, 0);
    });

    test('data terhapus tidak mengunci mata uang', () async {
      await deleteOneOfEach();
      // * Aset yang masih hidup di setUp belum punya nominal
      store.storage.box<Asset>().put(asset..openingBalanceMinor = 0);

      expect(CurrencyMigrationService(store.storage).hasAmounts(), isFalse);
    });
  });
}
