// Validasi baru menolak input yang akan ditolak server, tanpa mengunci data
// lama yang sudah bermasalah.
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_frequency.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/create_auto_group_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/update_auto_group_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/repositories/auto_transaction_repository_impl.dart';
import 'package:ikuyo_finance/features/auto_transaction/validators/create_auto_group_validator.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/category/models/create_category_params.dart';
import 'package:ikuyo_finance/features/category/models/update_category_params.dart';
import 'package:ikuyo_finance/features/category/repositories/category_repository_impl.dart';
import 'package:ikuyo_finance/features/transaction/models/create_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/models/update_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/repositories/transaction_repository_impl.dart';

import '../../support/fake_app_file_storage.dart';
import '../../support/objectbox_test_store.dart';
import '../../support/test_logger.dart';

void main() {
  setUpAll(bootstrapTestLogger);

  late ObjectBoxTestStore store;
  late Asset asset;
  late Category expense;
  late Category income;
  late TransactionRepositoryImpl transactions;
  late CategoryRepositoryImpl categories;
  late AutoTransactionRepositoryImpl autos;

  setUp(() async {
    store = await ObjectBoxTestStore.open();
    asset = Asset(name: 'Cash', type: 0, balance: 1000);
    expense = Category(name: 'Food', type: CategoryType.expense.index);
    income = Category(name: 'Salary', type: CategoryType.income.index);
    store.storage.box<Asset>().put(asset);
    store.storage.box<Category>().putMany([expense, income]);
    transactions = TransactionRepositoryImpl(store.storage);
    categories = CategoryRepositoryImpl(store.storage, FakeAppFileStorage());
    autos = AutoTransactionRepositoryImpl(store.storage);
  });
  tearDown(() => store.close());

  double balance() => store.storage.box<Asset>().get(asset.id)!.balance;
  int count() => store.storage.box<Transaction>().count();

  CreateTransactionParams mismatch() => CreateTransactionParams(
    assetUlid: asset.ulid,
    categoryUlid: income.ulid,
    type: CategoryType.expense,
    amount: 100,
  );

  Transaction legacyMismatch() {
    final t = Transaction(amount: 100, type: CategoryType.expense.index)
      ..asset.target = asset
      ..category.target = income;
    store.storage.box<Transaction>().put(t);
    return t;
  }

  group('jenis transaksi dan kategori', () {
    test('tambah dan salin banyak menolak pasangan yang berbeda', () async {
      final one = await transactions.createTransaction(mismatch()).run();
      final many = await transactions.createManyTransactions([
        mismatch(),
      ]).run();

      expect(one.isLeft(), isTrue);
      expect(
        many.getOrElse((_) => throw Exception()).data!.failedTransactions,
        hasLength(1),
      );
      expect(count(), 0);
      expect(balance(), 1000);
    });

    test('ubah menolak kategori yang jenisnya berbeda', () async {
      final t = Transaction(amount: 100, type: CategoryType.expense.index)
        ..asset.target = asset
        ..category.target = expense;
      store.storage.box<Transaction>().put(t);

      final result = await transactions
          .updateTransaction(
            UpdateTransactionParams(
              ulid: t.ulid,
              categoryUlid: income.ulid,
              type: CategoryType.expense,
            ),
          )
          .run();

      expect(result.isLeft(), isTrue);
      final stored = store.storage.box<Transaction>().get(t.id)!;
      expect(stored.category.target!.ulid, expense.ulid);
    });

    test(
      'data lama yang berbeda jenis tetap bisa diubah dan diperbaiki',
      () async {
        final t = legacyMismatch();

        final rename = await transactions
            .updateTransaction(
              UpdateTransactionParams(ulid: t.ulid, description: 'catatan'),
            )
            .run();
        expect(rename.isRight(), isTrue);

        final fix = await transactions
            .updateTransaction(
              UpdateTransactionParams(
                ulid: t.ulid,
                categoryUlid: expense.ulid,
                type: CategoryType.expense,
              ),
            )
            .run();
        expect(fix.isRight(), isTrue);
        final stored = store.storage.box<Transaction>().get(t.id)!;
        expect(stored.category.target!.ulid, expense.ulid);
      },
    );
  });

  group('kategori', () {
    test('anak berjenis lain ditolak saat dibuat', () async {
      final result = await categories
          .createCategory(
            CreateCategoryParams(
              name: 'Coffee',
              type: CategoryType.income,
              parentUlid: expense.ulid,
            ),
          )
          .run();

      expect(result.isLeft(), isTrue);
      expect(store.storage.box<Category>().count(), 2);
    });

    test(
      'dipakai anggaran: tidak bisa jadi pemasukan, tetapi bisa diperbaiki',
      () async {
        store.storage.box<Budget>().put(
          Budget(amountLimit: 10)..category.target = expense,
        );
        final broken = Budget(amountLimit: 10)..category.target = income;
        store.storage.box<Budget>().put(broken);

        final toIncome = await categories
            .updateCategory(
              UpdateCategoryParams(
                ulid: expense.ulid,
                name: expense.name,
                type: CategoryType.income,
              ),
            )
            .run();
        final toExpense = await categories
            .updateCategory(
              UpdateCategoryParams(
                ulid: income.ulid,
                name: income.name,
                type: CategoryType.expense,
              ),
            )
            .run();

        expect(toIncome.isLeft(), isTrue);
        expect(toExpense.isRight(), isTrue);
      },
    );
  });

  group('panjang teks grup otomatis', () {
    CreateAutoGroupParams params({String name = 'G', String? description}) =>
        CreateAutoGroupParams(
          name: name,
          description: description,
          frequency: AutoScheduleFrequency.daily,
          scheduleHour: 8,
          scheduleMinute: 0,
          startDate: DateTime.now(),
        );

    test('teks baru yang terlalu panjang ditolak', () async {
      final longName = await autos.createGroup(params(name: 'n' * 101)).run();
      final longDescription = await autos
          .createGroup(params(description: 'd' * 501))
          .run();
      final atLimit = await autos
          .createGroup(params(name: 'n' * 100, description: 'd' * 500))
          .run();

      expect(longName.isLeft(), isTrue);
      expect(longDescription.isLeft(), isTrue);
      expect(atLimit.isRight(), isTrue);
    });

    test('grup lama yang terlalu panjang tetap bisa diubah', () async {
      final group = AutoTransactionGroup(
        name: 'n' * 120,
        description: 'd' * 600,
        startDate: DateTime.now(),
      );
      store.storage.box<AutoTransactionGroup>().put(group);

      final unchanged = await autos
          .updateGroup(
            UpdateAutoGroupParams(
              ulid: group.ulid,
              name: group.name,
              description: () => group.description,
              scheduleHour: 9,
            ),
          )
          .run();
      final stillLong = await autos
          .updateGroup(UpdateAutoGroupParams(ulid: group.ulid, name: 'm' * 120))
          .run();
      final fixed = await autos
          .updateGroup(UpdateAutoGroupParams(ulid: group.ulid, name: 'Short'))
          .run();

      expect(unchanged.isRight(), isTrue);
      expect(stillLong.isLeft(), isTrue);
      expect(fixed.isRight(), isTrue);
    });

    test('formulir memberi pesan untuk teks yang terlalu panjang', () {
      expect(CreateAutoGroupValidator.name('n' * 101), isNotNull);
      expect(CreateAutoGroupValidator.name('n' * 100), isNull);
      expect(CreateAutoGroupValidator.nameLength(null), isNull);
      expect(CreateAutoGroupValidator.description('d' * 501), isNotNull);
      expect(CreateAutoGroupValidator.description('d' * 500), isNull);
    });
  });
}
