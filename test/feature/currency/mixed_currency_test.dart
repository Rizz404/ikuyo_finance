// Bagian 8: aset bercampur IDR, USD, dan JPY.
import 'dart:io';

import 'package:excel_community/excel_community.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/asset/models/create_asset_params.dart';
import 'package:ikuyo_finance/features/asset/models/get_assets_params.dart';
import 'package:ikuyo_finance/features/asset/models/update_asset_params.dart';
import 'package:ikuyo_finance/features/asset/repositories/asset_repository_impl.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_item_template.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_frequency.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/create_auto_item_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/update_auto_item_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/repositories/auto_transaction_repository_impl.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_notification_service.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_scheduler.dart';
import 'package:ikuyo_finance/features/backup/repositories/backup_repository_impl.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/budget/models/get_budgets_params.dart';
import 'package:ikuyo_finance/features/budget/models/update_budget_params.dart';
import 'package:ikuyo_finance/features/budget/repositories/budget_repository_impl.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/data_check/services/data_fixes.dart';
import 'package:ikuyo_finance/features/export/models/export_params.dart';
import 'package:ikuyo_finance/features/export/repositories/export_repository_impl.dart';
import 'package:ikuyo_finance/features/statistic/models/get_statistic_params.dart';
import 'package:ikuyo_finance/features/transaction/models/create_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/models/get_transactions_params.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/models/update_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/repositories/transaction_repository_impl.dart';

import '../../support/fake_app_file_storage.dart';
import '../../support/mixed_currencies.dart';
import '../../support/objectbox_test_store.dart';
import '../../support/test_logger.dart';

class _FakeNotif extends Fake implements AutoTransactionNotificationService {
  @override
  Future<void> showExecutionResult(
    AutoTransactionGroup group,
    int success,
    int failure,
    int skipped,
  ) async {}
}

T _data<T>(dynamic either) =>
    either.getOrElse((f) => throw Exception(f.message)).data as T;

void main() {
  setUpAll(bootstrapTestLogger);

  late ObjectBoxTestStore store;
  late MixedData data;
  ExchangeRates? rates;

  setUp(() async {
    store = await ObjectBoxTestStore.open();
    data = MixedData(store.storage);
    rates = testRates();
  });
  tearDown(() => store.close());

  TransactionRepositoryImpl transactions() =>
      TransactionRepositoryImpl(store.storage, () => rates);
  AssetRepositoryImpl assets() =>
      AssetRepositoryImpl(store.storage, FakeAppFileStorage(), () => rates);
  BudgetRepositoryImpl budgets() =>
      BudgetRepositoryImpl(store.storage, () => rates);
  AutoTransactionRepositoryImpl autos() =>
      AutoTransactionRepositoryImpl(store.storage);
  Asset reloadAsset(Asset a) => store.storage.box<Asset>().get(a.id)!;
  Transaction reload(Transaction t) =>
      store.storage.box<Transaction>().get(t.id)!;

  group('saldo dan total', () {
    test('saldo tiap aset tetap dalam mata uangnya', () async {
      final list = _data<List<Asset>>(
        await assets().getAssets(const GetAssetsParams(limit: 100)).run(),
      );
      expect(
        {for (final a in list) a.name: a.balanceMinor},
        {'Dompet': 68000, 'Bank': 1850, 'Koper': 2600},
      );
    });

    test('dijumlah per mata uang dulu, baru dikonversi', () {
      final bag = MoneyBag()
        ..add(CurrencyCode.idr, 68000)
        ..add(CurrencyCode.usd, 1850)
        ..add(CurrencyCode.jpy, 2600);

      final total = bag.total(CurrencyCode.idr, rates);

      // * 68.000 + 18,5 × 16.000 + 2.600 × 100
      expect(total.amount, 624000);
      expect(total.estimated, isTrue);
    });

    test('satu mata uang tidak pernah ditandai perkiraan', () {
      final bag = MoneyBag()
        ..add(CurrencyCode.idr, 100)
        ..add(CurrencyCode.usd, 500)
        ..add(CurrencyCode.usd, -500);

      expect(
        bag.total(CurrencyCode.idr, rates),
        const MoneyTotal(
          currency: CurrencyCode.idr,
          amount: 100,
          parts: {CurrencyCode.idr: 100},
        ),
      );
    });

    test('tanpa kurs tidak ada angka gabungan', () {
      final bag = MoneyBag()
        ..add(CurrencyCode.idr, 100)
        ..add(CurrencyCode.usd, 500);

      final total = bag.total(CurrencyCode.idr, null);

      expect(total.amount, isNull);
      expect(total.estimated, isFalse);
      expect(total.parts, {CurrencyCode.idr: 100, CurrencyCode.usd: 500});
    });

    test('statistik dikonversi ke mata uang utama', () async {
      final dynamic summary = _data(
        await transactions()
            .getStatisticSummary(
              GetStatisticParams(
                startDate: DateTime(2026, 12),
                endDate: DateTime(2026, 12, 31),
              ),
            )
            .run(),
      );

      expect(summary.totalExpense, 32000 + 24000 + 40000);
      expect(summary.expense.estimated, isTrue);
      expect(summary.expenseSummaries.single.totalAmount, 96000);
      expect(summary.totalIncome, 0);
    });

    test('statistik tanpa kurs tetap memuat tiap mata uang', () async {
      rates = null;

      final dynamic summary = _data(
        await transactions()
            .getStatisticSummary(
              GetStatisticParams(
                startDate: DateTime(2026, 12),
                endDate: DateTime(2026, 12, 31),
              ),
            )
            .run(),
      );

      expect(summary.expense.amount, isNull);
      expect(summary.expense.parts, {
        CurrencyCode.idr: 32000,
        CurrencyCode.usd: 150,
        CurrencyCode.jpy: 400,
      });
    });
  });

  group('anggaran', () {
    Future<dynamic> progress() async => _data(
      await budgets()
          .getBudgetProgress(
            ulid: data.budget.ulid,
            now: DateTime(2026, 12, 15),
          )
          .run(),
    );

    test('pengeluaran mata uang lain dikonversi dan ditandai', () async {
      final dynamic p = await progress();

      expect(p.spentMinor, 96000);
      expect(p.spending.estimated, isTrue);
      expect(p.currency, CurrencyCode.idr);
    });

    test('tanpa kurs progres tidak dihitung', () async {
      rates = null;

      final dynamic p = await progress();

      expect(p.isUnknown, isTrue);
      expect(p.ratio, isNull);
      expect(p.isOverspent, isFalse);
    });

    test('mengganti mata uang utama tidak mengubah batas', () async {
      CurrencyMigrationService(store.storage).changeCurrency(CurrencyCode.usd);

      final dynamic p = await progress();

      expect(store.storage.box<Budget>().getAll().single.currency, 'idr');
      expect(p.limitMinor, 200000);
      expect(p.spentMinor, 96000);
    });

    test('mata uang anggaran hanya berganti bersama batas baru', () async {
      final ulid = data.budget.ulid;
      final refused = await budgets()
          .updateBudget(
            UpdateBudgetParams(ulid: ulid, currency: CurrencyCode.usd),
          )
          .run();
      expect(refused.isLeft(), isTrue);

      await budgets()
          .updateBudget(
            UpdateBudgetParams(
              ulid: ulid,
              currency: CurrencyCode.usd,
              amountLimit: 12.5,
            ),
          )
          .run();

      final stored = store.storage.box<Budget>().getAll().single;
      expect((stored.currency, stored.amountLimitMinor), ('usd', 1250));
    });
  });

  group('filter dan urutan', () {
    Future<List<String?>> listed({
      double? min,
      double? max,
      SortOrder order = SortOrder.ascending,
    }) async => [
      for (final t in _data<List<Transaction>>(
        await transactions()
            .getTransactions(
              GetTransactionsParams(
                limit: 100,
                sortBy: TransactionSortBy.amount,
                sortOrder: order,
                minAmount: min,
                maxAmount: max,
              ),
            )
            .run(),
      ))
        t.description,
    ];

    test('memakai nilai konversi ke mata uang utama', () async {
      // * Kopi ≈ 24.000, Nasi 32.000, Kereta ≈ 40.000
      expect(await listed(), ['Kopi', 'Nasi', 'Kereta']);
      expect(await listed(order: SortOrder.descending), [
        'Kereta',
        'Nasi',
        'Kopi',
      ]);
      expect(await listed(min: 25000, max: 39000), ['Nasi']);
    });

    test('tanpa kurs: per mata uang, filter hanya kelompok utama', () async {
      rates = null;

      expect(await listed(), ['Nasi', 'Kopi', 'Kereta']);
      expect(await listed(min: 100000), ['Kopi', 'Kereta']);
    });

    test('urutan dan filter saldo aset', () async {
      Future<List<String>> names({double? min}) async => [
        for (final a in _data<List<Asset>>(
          await assets()
              .getAssets(
                GetAssetsParams(
                  limit: 100,
                  sortBy: AssetSortBy.balance,
                  sortOrder: AssetSortOrder.ascending,
                  minBalance: min,
                ),
              )
              .run(),
        ))
          a.name,
      ];

      // * 68.000, ≈ 296.000, ≈ 260.000
      expect(await names(), ['Dompet', 'Koper', 'Bank']);
      expect(await names(min: 270000), ['Bank']);
    });

    test('urutan batas anggaran', () async {
      final box = store.storage.box<Budget>();
      box.put(Budget(amountLimitMinor: 1000, currency: 'usd'));

      final list = _data<List<Budget>>(
        await budgets()
            .getBudgets(
              const GetBudgetsParams(
                sortBy: BudgetSortBy.amountLimit,
                sortOrder: BudgetSortOrder.descending,
              ),
            )
            .run(),
      );

      // * $10,00 ≈ 160.000 di bawah 200.000
      expect([for (final b in list) b.currency], ['idr', 'usd']);
    });
  });

  group('nominal mengikuti mata uang aset (kesalahan 100 kali)', () {
    for (final main in [CurrencyCode.idr, CurrencyCode.usd]) {
      group('mata uang utama ${main.name}', () {
        setUp(
          () => CurrencyMigrationService(store.storage).changeCurrency(main),
        );

        test('tambah memakai desimal aset', () async {
          for (final (asset, typed, minor) in [
            (data.usd, 12.5, 1250),
            (data.idr, 12500.0, 12500),
            (data.jpy, 700.0, 700),
          ]) {
            final created = _data<Transaction>(
              await transactions()
                  .createTransaction(
                    CreateTransactionParams(
                      assetUlid: asset.ulid,
                      amount: typed,
                    ),
                  )
                  .run(),
            );
            expect(created.amountMinor, minor, reason: asset.name);
          }
        });

        test('ubah memakai desimal aset', () async {
          await transactions()
              .updateTransaction(
                UpdateTransactionParams(ulid: data.coffee.ulid, amount: 2.25),
              )
              .run();

          expect(reload(data.coffee).amountMinor, 225);
        });

        test('salin banyak memakai desimal tiap aset', () async {
          final result = _data<dynamic>(
            await transactions().createManyTransactions([
              CreateTransactionParams(assetUlid: data.usd.ulid, amount: 1.5),
              CreateTransactionParams(assetUlid: data.idr.ulid, amount: 1500),
            ]).run(),
          );

          expect(
            [for (final t in result.successfulTransactions) t.amountMinor],
            [150, 1500],
          );
        });

        test('nominal yang diketik untuk mata uang lain ditolak', () async {
          final params = CreateTransactionParams(
            assetUlid: data.usd.ulid,
            amount: 5000,
            amountCurrency: CurrencyCode.idr,
          );
          expect(
            (await transactions().createTransaction(params).run()).isLeft(),
            isTrue,
          );
          final many = _data<dynamic>(
            await transactions().createManyTransactions([params]).run(),
          );
          expect(many.successfulTransactions, isEmpty);
        });

        test('pindah mata uang wajib nominal baru', () async {
          Future<bool> move({double? amount, CurrencyCode? typed}) async =>
              (await transactions()
                      .updateTransaction(
                        UpdateTransactionParams(
                          ulid: data.lunch.ulid,
                          assetUlid: data.usd.ulid,
                          amount: amount,
                          amountCurrency: typed,
                        ),
                      )
                      .run())
                  .isRight();

          expect(await move(), isFalse);
          expect(await move(amount: 32000), isFalse);
          expect(await move(amount: 2, typed: CurrencyCode.idr), isFalse);
          expect(reload(data.lunch).asset.targetId, data.idr.id);
          expect(reload(data.lunch).amountMinor, 32000);

          expect(await move(amount: 2, typed: CurrencyCode.usd), isTrue);
          expect(reload(data.lunch).amountMinor, 200);
        });

        test('edit saldo memakai desimal aset', () async {
          await assets()
              .updateAsset(
                UpdateAssetParams(ulid: data.usd.ulid, balance: 100.5),
              )
              .run();
          await assets()
              .updateAsset(
                UpdateAssetParams(ulid: data.idr.ulid, balance: 100500),
              )
              .run();

          // * Saldo = saldo awal - pengeluaran
          expect(reloadAsset(data.usd).openingBalanceMinor, 10050 + 150);
          expect(reloadAsset(data.idr).openingBalanceMinor, 100500 + 32000);
        });

        test('aset baru memakai desimal mata uangnya', () async {
          final made = _data<Asset>(
            await assets()
                .createAsset(
                  const CreateAssetParams(
                    name: 'Tabungan',
                    type: AssetType.bank,
                    balance: 7.25,
                    currency: CurrencyCode.usd,
                  ),
                )
                .run(),
          );

          expect((made.currency, made.openingBalanceMinor), ('usd', 725));
        });

        test('perbaikan Periksa Data tidak mengubah arti nominal', () {
          final fixes = DataFixes(store.storage.store);
          final orphan = Transaction(
            amountMinor: 5000,
            type: CategoryType.income.index,
          );
          store.storage.box<Transaction>().put(orphan);
          final legacy = CurrencyBook.read(store.storage.store).legacy;
          final other = legacy == CurrencyCode.idr ? data.usd : data.idr;
          final same = legacy == CurrencyCode.idr ? data.idr : data.usd;

          expect(
            () => fixes.moveToAsset([orphan.ulid], other.ulid),
            throwsStateError,
          );
          expect(reload(orphan).asset.target, isNull);

          fixes.moveToAsset([orphan.ulid], same.ulid);
          expect(reload(orphan).asset.targetId, same.id);
          final before = reloadAsset(same).openingBalanceMinor!;
          fixes.convertToExpense(orphan.ulid, keepBalance: true);
          expect(reload(orphan).amountMinor, 5000);
          expect(reloadAsset(same).openingBalanceMinor, before + 10000);
        });
      });
    }

    test('perbaikan pemasukan memakai nominal asetnya sendiri', () {
      final income = Transaction(
        amountMinor: 250,
        type: CategoryType.income.index,
      )..asset.target = data.usd;
      store.storage.box<Transaction>().put(income);

      DataFixes(
        store.storage.store,
      ).convertToExpense(income.ulid, keepBalance: true);

      expect(reloadAsset(data.usd).openingBalanceMinor, 2500);
      expect(reload(income).amountMinor, 250);
    });
  });

  group('mata uang aset terkunci', () {
    Future<bool> change(Asset asset, {double? balance}) async =>
        (await assets()
                .updateAsset(
                  UpdateAssetParams(
                    ulid: asset.ulid,
                    currency: CurrencyCode.jpy,
                    balance: balance,
                  ),
                )
                .run())
            .isRight();

    test('setelah punya transaksi, juga yang sudah dihapus', () async {
      expect(await change(data.usd, balance: 1), isFalse);
      await transactions().deleteTransaction(ulid: data.coffee.ulid).run();
      expect(await change(data.usd, balance: 1), isFalse);
      expect(assets().isCurrencyLocked(data.usd), isTrue);
      expect(reloadAsset(data.usd).currency, 'usd');
    });

    test('setelah punya item otomatis, juga yang sudah dihapus', () async {
      final asset = Asset(name: 'Baru', type: 0, currency: 'idr')
        ..openingBalanceMinor = 0;
      store.storage.box<Asset>().put(asset);
      store.storage.box<AutoTransactionItem>().put(
        AutoTransactionItem(amountMinor: 1, deletedAt: DateTime.now())
          ..asset.target = asset,
      );

      expect(await change(asset), isFalse);
    });

    test('tanpa riwayat bisa diganti, saldo lama tidak dipakai lagi', () async {
      final asset = Asset(name: 'Baru', type: 0, currency: 'idr')
        ..openingBalanceMinor = 5000;
      store.storage.box<Asset>().put(asset);

      expect(await change(asset), isFalse);
      expect(await change(asset, balance: 40), isTrue);
      expect(
        (reloadAsset(asset).currency, reloadAsset(asset).openingBalanceMinor),
        ('jpy', 40),
      );
    });
  });

  group('item otomatis', () {
    late AutoTransactionGroup group;
    setUp(() {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      group = AutoTransactionGroup(
        name: 'Harian',
        frequency: AutoScheduleFrequency.daily.index,
        scheduleHour: 0,
        startDate: DateTime(2020),
        nextExecutedAt: today,
      );
      store.storage.box<AutoTransactionGroup>().put(group);
    });

    AutoItemTemplate template(
      Asset asset,
      int minor, [
      CurrencyCode? currency,
    ]) => AutoItemTemplate(
      assetUlid: asset.ulid,
      type: CategoryType.expense,
      amountMinor: minor,
      currency: currency,
    );

    Future<AutoTransactionItem> add(Asset asset, int minor) async =>
        _data<AutoTransactionItem>(
          await autos()
              .createItem(
                CreateAutoItemParams(
                  groupUlid: group.ulid,
                  template: template(asset, minor),
                  sortOrder: 0,
                ),
              )
              .run(),
        );

    test('pindah ke aset bermata uang lain wajib nominal baru', () async {
      final item = await add(data.idr, 5000);
      Future<bool> update(AutoItemTemplate t) async =>
          (await autos()
                  .updateItem(
                    UpdateAutoItemParams(ulid: item.ulid, template: t),
                  )
                  .run())
              .isRight();

      expect(await update(template(data.usd, 5000)), isFalse);
      expect(await update(template(data.usd, 5000, CurrencyCode.idr)), isFalse);
      expect(await update(template(data.usd, 125, CurrencyCode.usd)), isTrue);
    });

    test('item tanpa aset juga wajib nominal baru', () async {
      final item = AutoTransactionItem(type: 1, amountMinor: 5000)
        ..group.target = group;
      store.storage.box<AutoTransactionItem>().put(item);
      Future<bool> update(AutoItemTemplate t) async =>
          (await autos()
                  .updateItem(
                    UpdateAutoItemParams(ulid: item.ulid, template: t),
                  )
                  .run())
              .isRight();

      expect(await update(template(data.usd, 5000)), isFalse);
      expect(await update(template(data.usd, 125, CurrencyCode.usd)), isTrue);
    });

    test('dibukukan dalam mata uang asetnya, apa pun yang utama', () async {
      await add(data.usd, 125);
      await add(data.jpy, 90);
      CurrencyMigrationService(store.storage).changeCurrency(CurrencyCode.jpy);

      await AutoTransactionScheduler(
        repo: autos(),
        transactionRepo: transactions(),
        notifService: _FakeNotif(),
      ).runPendingExecutions();

      final booked = store.storage
          .box<Transaction>()
          .getAll()
          .where((t) => t.recurringItemUlid != null)
          .toList();
      expect(
        {for (final t in booked) t.asset.target!.name: t.amountMinor},
        {'Bank': 125, 'Koper': 90},
      );
    });
  });

  group('ekspor', () {
    test('mata uang di tiap baris, total tidak dicampur', () async {
      final dir = Directory.systemTemp.createTempSync('ikuyo_mixed_');
      addTearDown(() => dir.deleteSync(recursive: true));

      final path = _data<String>(
        await ExportRepositoryImpl(store.storage)
            .exportToExcel(
              params: const ExportParams(),
              exportDirectory: dir.path,
              labels: const {},
            )
            .run(),
      );
      final book = Excel.decodeBytes(File(path).readAsBytesSync());
      List<List<String>> rows(String sheet) => [
        for (final row in book.tables[sheet]!.rows)
          [for (final cell in row) '${cell?.value ?? ''}'],
      ];

      final tx = rows('Transactions');
      expect(tx.first.last, 'Currency');
      expect(
        {for (final r in tx.skip(1).take(3)) (r[7], r.last)},
        {('Rp 32,000', 'IDR'), (r'$ 1.5', 'USD'), ('¥ 400', 'JPY')},
      );
      final summary = {
        for (final r in tx.skip(4))
          if (r.first.isNotEmpty) r.first: r[1],
      };
      expect(summary['Total Expense (IDR)'], 'Rp 32,000');
      expect(summary['Total Expense (USD)'], r'$ 1.5');
      expect(summary['Total Expense (JPY)'], '¥ 400');
      expect(summary.keys, isNot(contains('Total Expense')));

      final assetRows = {
        for (final r in rows('Assets').skip(1))
          if (r.first.isNotEmpty) r.first: r[1],
      };
      expect(assetRows['Total Balance (IDR)'], 'Rp 68,000');
      expect(assetRows['Total Balance (USD)'], r'$ 18.5');
      expect(assetRows['Total Balance (JPY)'], '¥ 2,600');
    });
  });

  test('aset kosong bermata uang lain tidak dianggap data campuran', () async {
    final only = await ObjectBoxTestStore.open();
    addTearDown(only.close);
    final service = CurrencyMigrationService(only.storage)
      ..markStoredCurrency(CurrencyCode.idr);
    only.storage.box<Asset>().put(
      Asset(name: 'Kosong', type: 0, currency: 'usd')..openingBalanceMinor = 0,
    );

    expect(service.hasOtherCurrencies(), isFalse);
    expect(
      CurrencyMigrationService(store.storage).hasOtherCurrencies(),
      isTrue,
    );
  });

  test('backup 3.0.0 bolak-balik menjaga tiap mata uang', () async {
    CurrencyMigrationService(store.storage).changeCurrency(CurrencyCode.usd);
    final source = BackupRepositoryImpl(store.storage);
    final backup = _data<dynamic>(await source.exportData().run());
    final other = await ObjectBoxTestStore.open();
    addTearDown(other.close);
    final target = BackupRepositoryImpl(other.storage);

    expect((await target.importData(backup).run()).isRight(), isTrue);

    final again = _data<dynamic>(await target.exportData().run());
    expect(again.data, backup.data);
    final book = CurrencyBook.read(other.storage.store);
    expect(book.main, CurrencyCode.usd);
    expect(book.legacy, CurrencyBook.read(store.storage.store).legacy);
    expect(
      {for (final a in other.storage.box<Asset>().getAll()) a.currency},
      {'idr', 'usd', 'jpy'},
    );
  });
}
