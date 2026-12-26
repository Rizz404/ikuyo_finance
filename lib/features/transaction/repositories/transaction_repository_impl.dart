import 'package:easy_localization/easy_localization.dart'
    show StringTranslateExtension;
import 'package:ikuyo_finance/core/wrapper/user_exception.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:fpdart/fpdart.dart' hide Order;
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/core/id/entity_id.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_book.dart';
import 'package:ikuyo_finance/core/currency/utils/money.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/core/utils/local_time.dart';
import 'package:ikuyo_finance/core/storage/query_extensions.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';
import 'package:ikuyo_finance/core/wrapper/failure.dart';
import 'package:ikuyo_finance/core/wrapper/success.dart';
import 'package:ikuyo_finance/features/statistic/models/category_summary.dart';
import 'package:ikuyo_finance/features/statistic/models/get_statistic_params.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction_effective_date.dart';
import 'package:ikuyo_finance/features/transaction/models/create_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/models/get_transactions_params.dart';
import 'package:ikuyo_finance/features/transaction/models/update_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/repositories/transaction_repository.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

// * Satu aturan arah untuk semua jalur (sama dengan Transaction.direction,
// * backfill, dan import backup): type eksplisit → tipe kategori → income.
// * Income untuk baris tanpa kategori & tanpa type adalah semantik saldo lama.
CategoryType _resolveDirection(Category? category, CategoryType? type) {
  return type ?? category?.categoryType ?? CategoryType.income;
}

// * Server menolak transaksi yang jenisnya berbeda dari kategorinya
bool _isKindMismatch(Category category, CategoryType? type) =>
    type != null && type != category.categoryType;

class TransactionRepositoryImpl implements TransactionRepository {
  final ObjectBoxStorage _storage;

  /// Kurs terakhir yang berhasil diambil; null berarti tidak dikonversi
  final RateReader? _rates;

  const TransactionRepositoryImpl(this._storage, [this._rates]);

  Box<Transaction> get _box => _storage.box<Transaction>();
  Box<Asset> get _assetBox => _storage.box<Asset>();
  Box<Category> get _categoryBox => _storage.box<Category>();

  CurrencyBook get _book => CurrencyBook.read(_storage.store);

  // * Jumlah desimal mengikuti mata uang asetnya, bukan mata uang utama
  int _toMinor(double amount, CurrencyCode code) =>
      amountToMinor(amount, CurrencyBook.digits(code));

  // * Batas yang sama dengan item otomatis. Nominal lama yang tidak berubah
  // * dibiarkan, supaya bagian lain transaksinya tetap bisa diubah
  int _ensureValidAmount(int minor, {int? stored}) {
    if (minor != stored && (minor <= 0 || !isWithinServerLimit(minor))) {
      throw UserException(LocaleKeys.transactionMessageInvalidAmount.tr());
    }
    return minor;
  }

  int _typedMinor(double amount, CurrencyCode code, {int? stored}) {
    final int minor;
    try {
      minor = _toMinor(amount, code);
    } on ArgumentError {
      throw UserException(LocaleKeys.transactionMessageInvalidAmount.tr());
    }
    return _ensureValidAmount(minor, stored: stored);
  }

  bool _wrongCurrency(CurrencyCode? typed, Asset? asset) =>
      typed != null && typed != _book.of(asset);

  /// Apakah semua nominal sudah dalam mata uang utama
  bool _singleCurrency(CurrencyBook book) => {
    book.legacy,
    for (final asset in _assetBox.getAll()) book.of(asset),
  }.every((code) => code == book.main);

  // * Data terhapus diperlakukan sama seperti tidak ada
  Asset? _findAsset(String ulid) => _assetBox
      .query(Asset_.ulid.equals(ulid).and(Asset_.deletedAt.isNull()))
      .findFirstAndClose();

  Category? _findCategory(String ulid) => _categoryBox
      .query(Category_.ulid.equals(ulid).and(Category_.deletedAt.isNull()))
      .findFirstAndClose();

  Transaction? _findTransaction(String ulid) => _box
      .query(
        Transaction_.ulid.equals(ulid).and(Transaction_.deletedAt.isNull()),
      )
      .findFirstAndClose();

  @override
  TaskEither<Failure, Success<Transaction>> createTransaction(
    CreateTransactionParams params,
  ) {
    return TaskEither.tryCatch(
      () async {
        logService('Buat transaksi', 'aset: ${params.assetUlid}');

        // * Saldo aset dihitung dari transaksi, jadi hanya transaksi yang ditulis
        return _storage.store.runInTransaction(TxMode.write, () {
          // * Get asset (required)
          final asset = _findAsset(params.assetUlid);

          if (asset == null) {
            throw UserException(
              LocaleKeys.transactionMessageAssetNotFound.tr(),
            );
          }
          if (_wrongCurrency(params.amountCurrency, asset)) {
            throw UserException(LocaleKeys.transactionMessageNewAmount.tr());
          }

          // * Tanpa tanggal pilihan: tanggal tercatat = saat dibuat (F6)
          final recordedAt = DateTime.now();
          final date = params.transactionDate ?? recordedAt;
          final transaction = Transaction(
            amountMinor: params.amountMinor == null
                ? _typedMinor(params.amount, _book.of(asset))
                : _ensureValidAmount(params.amountMinor!),
            transactionDate: date,
            occurredOn: localDay(date),
            isAdjustment: false,
            description: params.description,
            imagePath: params.imagePath,
            createdAt: recordedAt,
            updatedAt: recordedAt,
          );

          transaction.asset.target = asset;

          // * Set category jika ada
          if (params.categoryUlid != null) {
            final category = _findCategory(params.categoryUlid!);

            if (category == null) {
              throw UserException(
                LocaleKeys.transactionMessageCategoryNotFound.tr(),
              );
            }

            if (_isKindMismatch(category, params.type)) {
              throw UserException(
                LocaleKeys.transactionMessageKindMismatch.tr(),
              );
            }

            transaction.category.target = category;
          }

          final direction = _resolveDirection(
            transaction.category.target,
            params.type,
          );
          transaction.type = direction.index;
          _box.put(transaction);

          logInfo('Transaksi berhasil dibuat');

          return Success(
            message: LocaleKeys.transactionMessageCreated.tr(),
            data: transaction,
          );
        });
      },
      (error, stackTrace) {
        logError('Gagal membuat transaksi', error, stackTrace);
        return Failure(
          message: error is UserException
              ? error.message
              : LocaleKeys.transactionMessageCreateFailed.tr(),
        );
      },
    );
  }

  @override
  TaskEither<Failure, Success<BulkCreateResult>> createManyTransactions(
    List<CreateTransactionParams> paramsList,
  ) {
    return TaskEither.tryCatch(
      () async {
        logService('Buat banyak transaksi', 'jumlah: ${paramsList.length}');

        final result = _createMany(paramsList, byUser: true);
        final failedTransactions = result.failedTransactions;
        final message = failedTransactions.isEmpty
            ? LocaleKeys.transactionMessageCreatedMany.tr(
                namedArgs: {'count': '${result.successfulTransactions.length}'},
              )
            : LocaleKeys.transactionMessageCreatedPartly.tr(
                namedArgs: {
                  'success': '${result.successfulTransactions.length}',
                  'failure': '${failedTransactions.length}',
                },
              );

        return Success(message: message, data: result);
      },
      (error, stackTrace) {
        logError('Gagal membuat banyak transaksi', error, stackTrace);
        return Failure(message: LocaleKeys.transactionMessageCreateFailed.tr());
      },
    );
  }

  // * Jalur scheduler: template lama yang jenisnya beda atau nominalnya di luar
  // * batas tetap dibukukan, lalu ditandai pemeriksa data, supaya jadwalnya
  // * tidak gagal diam-diam
  @override
  BulkCreateResult createManyTransactionsSync(
    List<CreateTransactionParams> paramsList,
  ) => _createMany(paramsList, byUser: false);

  @override
  bool transactionExistsSync(String ulid) =>
      _box.query(Transaction_.ulid.equals(ulid)).countAndClose() > 0;

  BulkCreateResult _createMany(
    List<CreateTransactionParams> paramsList, {
    required bool byUser,
  }) {
    return _storage.store.runInTransaction(TxMode.write, () {
      final List<Transaction> successfulTransactions = [];
      final List<BulkCreateFailure> failedTransactions = [];

      for (int i = 0; i < paramsList.length; i++) {
        final params = paramsList[i];

        try {
          // * Get asset (required)
          final asset = _findAsset(params.assetUlid);

          if (asset == null) {
            failedTransactions.add(
              BulkCreateFailure(
                params: params,
                errorMessage: LocaleKeys.transactionMessageAssetNotFound.tr(),
                index: i,
              ),
            );
            continue;
          }

          if (_wrongCurrency(params.amountCurrency, asset)) {
            failedTransactions.add(
              BulkCreateFailure(
                params: params,
                errorMessage: LocaleKeys.transactionMessageNewAmount.tr(),
                index: i,
              ),
            );
            continue;
          }

          // * Tanpa tanggal pilihan: tanggal tercatat = saat dibuat (F6)
          final recordedAt = DateTime.now();
          final date = params.transactionDate ?? recordedAt;
          final recurring = params.recurring;
          final amountMinor =
              params.amountMinor ?? _typedMinor(params.amount, _book.of(asset));
          if (byUser) _ensureValidAmount(amountMinor);
          final transaction = Transaction(
            ulid: recurring == null
                ? null
                : recurringTransactionId(
                    recurring.itemUlid,
                    recurring.scheduledFor,
                  ),
            recurringItemUlid: recurring?.itemUlid,
            scheduledFor: recurring?.scheduledFor,
            amountMinor: amountMinor,
            transactionDate: date,
            occurredOn:
                recurring?.scheduledFor.substring(0, 10) ?? localDay(date),
            isAdjustment: false,
            description: params.description,
            imagePath: params.imagePath,
            createdAt: recordedAt,
            updatedAt: recordedAt,
          );

          transaction.asset.target = asset;

          // * Set category jika ada
          if (params.categoryUlid != null) {
            final category = _findCategory(params.categoryUlid!);

            if (category == null) {
              failedTransactions.add(
                BulkCreateFailure(
                  params: params,
                  errorMessage: LocaleKeys.transactionMessageCategoryNotFound
                      .tr(),
                  index: i,
                ),
              );
              continue;
            }

            if (byUser && _isKindMismatch(category, params.type)) {
              failedTransactions.add(
                BulkCreateFailure(
                  params: params,
                  errorMessage: LocaleKeys.transactionMessageKindMismatch.tr(),
                  index: i,
                ),
              );
              continue;
            }

            transaction.category.target = category;
          }

          final direction = _resolveDirection(
            transaction.category.target,
            params.type,
          );
          transaction.type = direction.index;
          _box.put(transaction);

          successfulTransactions.add(transaction);
        } catch (e) {
          failedTransactions.add(
            BulkCreateFailure(
              params: params,
              errorMessage: e.toString(),
              index: i,
            ),
          );
        }
      }

      logInfo(
        'Bulk create selesai: ${successfulTransactions.length} berhasil, ${failedTransactions.length} gagal',
      );

      return BulkCreateResult(
        successfulTransactions: successfulTransactions,
        failedTransactions: failedTransactions,
      );
    });
  }

  @override
  TaskEither<Failure, SuccessCursor<Transaction>> getTransactions(
    GetTransactionsParams params,
  ) {
    return TaskEither.tryCatch(
      () async {
        logService(
          'Ambil transaksi',
          'cursor: ${params.cursor}, limit: ${params.limit}, urutkan: ${params.sortBy}',
        );

        // * Build conditions list
        final List<Condition<Transaction>> conditions = [
          Transaction_.deletedAt.isNull(),
        ];

        // * Date range filter: tanggal efektif (transactionDate ?? createdAt)
        final dateCondition = effectiveDateCondition(
          from: params.startDate,
          to: params.endDate,
        );
        if (dateCondition != null) conditions.add(dateCondition);

        // * Filter nominal. Data campuran dibandingkan menurut nilai konversi,
        // * jadi tidak bisa disaring di query
        final min = params.minAmount;
        final max = params.maxAmount;
        final book = _book;
        final byAmount =
            min != null ||
            max != null ||
            params.sortBy == TransactionSortBy.amount;
        final mixed = byAmount && !_singleCurrency(book);
        if (min != null && !mixed) {
          conditions.add(
            Transaction_.amountMinor.greaterOrEqual(_toMinor(min, book.main)),
          );
        }
        if (max != null && !mixed) {
          conditions.add(
            Transaction_.amountMinor.lessOrEqual(_toMinor(max, book.main)),
          );
        }

        // * Case-insensitive search by description
        if (params.searchQuery != null && params.searchQuery!.isNotEmpty) {
          conditions.add(
            Transaction_.description.contains(
              params.searchQuery!,
              caseSensitive: false,
            ),
          );
        }

        // * Build query with conditions
        Condition<Transaction> combinedCondition = conditions.first;
        for (int i = 1; i < conditions.length; i++) {
          combinedCondition = combinedCondition.and(conditions[i]);
        }
        final queryBuilder = _box.query(combinedCondition);

        // * Apply sorting based on sortBy parameter
        final orderFlags = params.sortOrder == SortOrder.descending
            ? Order.descending
            : 0;

        switch (params.sortBy) {
          case TransactionSortBy.amount:
            queryBuilder.order(Transaction_.amountMinor, flags: orderFlags);
            break;
          case TransactionSortBy.createdAt:
            queryBuilder.order(Transaction_.createdAt, flags: orderFlags);
            break;
          case TransactionSortBy.transactionDate:
            // * Secondary sort by createdAt for transactions on same date
            queryBuilder.order(Transaction_.transactionDate, flags: orderFlags);
            queryBuilder.order(Transaction_.createdAt, flags: Order.descending);
            break;
        }

        final builtQuery = queryBuilder.build();
        final allResults = builtQuery.find();
        builtQuery.close();

        // * Filter by asset (ObjectBox doesn't support ToOne query directly)
        var filteredResults = allResults;
        if (params.assetUlid != null) {
          filteredResults = filteredResults
              .where((t) => t.asset.target?.ulid == params.assetUlid)
              .toList();
        }

        // * Filter by category
        if (params.categoryUlid != null) {
          filteredResults = filteredResults
              .where((t) => t.category.target?.ulid == params.categoryUlid)
              .toList();
        }

        if (mixed) {
          filteredResults = arrangeByAmount(
            filteredResults,
            currencyOf: book.ofTransaction,
            minorOf: (t) => t.amountMinor!,
            main: book.main,
            rates: _rates?.call(),
            min: min,
            max: max,
            descending: params.sortBy == TransactionSortBy.amount
                ? params.sortOrder == SortOrder.descending
                : null,
            tieBreak: (a, b) => a.id.compareTo(b.id),
          );
        }

        // * Cursor-based pagination (offset-based internally)
        final offset = params.cursor != null
            ? int.tryParse(params.cursor!) ?? 0
            : 0;

        final startIndex = offset < filteredResults.length
            ? offset
            : filteredResults.length;
        final endIndex =
            (startIndex + params.limit + 1) < filteredResults.length
            ? startIndex + params.limit + 1
            : filteredResults.length;
        final results = filteredResults.sublist(startIndex, endIndex);

        final hasMore = results.length > params.limit;
        final transactions = hasMore
            ? results.sublist(0, params.limit)
            : results;

        final cursorInfo = CursorInfo(
          nextCursor: hasMore ? (offset + params.limit).toString() : '',
          hasNextPage: hasMore,
          perPage: params.limit,
        );

        logInfo('Transaksi diambil: ${transactions.length}, adaLagi: $hasMore');

        return SuccessCursor(
          message: 'Transaksi berhasil diambil',
          data: transactions,
          cursor: cursorInfo,
        );
      },
      (error, stackTrace) {
        logError('Gagal mengambil transaksi', error, stackTrace);
        return Failure(message: LocaleKeys.transactionMessageLoadFailed.tr());
      },
    );
  }

  @override
  TaskEither<Failure, Success<Transaction>> getTransactionById({
    required String ulid,
  }) {
    return TaskEither.tryCatch(
      () async {
        logService('Ambil transaksi berdasarkan id', ulid);

        final transaction = _findTransaction(ulid);

        if (transaction == null) {
          throw UserException(LocaleKeys.transactionMessageNotFound.tr());
        }

        logInfo('Transaksi berhasil diambil');
        return Success(
          message: 'Transaksi berhasil diambil',
          data: transaction,
        );
      },
      (error, stackTrace) {
        logError('Gagal mengambil transaksi berdasarkan id', error, stackTrace);
        return Failure(
          message: error is UserException
              ? error.message
              : LocaleKeys.transactionMessageLoadFailed.tr(),
        );
      },
    );
  }

  @override
  TaskEither<Failure, Success<Transaction>> updateTransaction(
    UpdateTransactionParams params,
  ) {
    return TaskEither.tryCatch(
      () async {
        logService('Perbarui transaksi', params.ulid);

        return _storage.store.runInTransaction(TxMode.write, () {
          final transaction = _findTransaction(params.ulid);

          if (transaction == null) {
            throw UserException(LocaleKeys.transactionMessageNotFound.tr());
          }

          final oldCategory = transaction.category.target;
          final oldDirection = transaction.direction;
          final oldCurrency = _book.ofTransaction(transaction);

          // * Update fields jika ada
          if (params.transactionDate != null) {
            transaction.transactionDate = params.transactionDate;
            transaction.occurredOn = localDay(params.transactionDate!);
          }
          if (params.description != null) {
            transaction.description = params.description;
          }
          if (params.imagePath != null) {
            transaction.imagePath = params.imagePath;
          }

          // * Update asset jika ada
          if (params.assetUlid != null) {
            final newAsset = _findAsset(params.assetUlid!);

            if (newAsset == null) {
              throw UserException(
                LocaleKeys.transactionMessageAssetNotFound.tr(),
              );
            }

            final book = _book;
            if (book.of(newAsset) != book.ofTransaction(transaction)) {
              // * Tanpa aset: angkanya milik mata uang lama, jadi hanya boleh
              // * ke aset bermata uang sama
              if (transaction.asset.target == null) {
                throw UserException(
                  LocaleKeys.transactionMessageOrphanCurrency.tr(),
                );
              }
              // * Angka lama tidak boleh berganti arti diam-diam
              if (params.amount == null || params.amountCurrency == null) {
                throw UserException(
                  LocaleKeys.transactionMessageNewAmount.tr(),
                );
              }
            }

            transaction.asset.target = newAsset;
          }

          if (params.amount != null) {
            if (_wrongCurrency(
              params.amountCurrency,
              transaction.asset.target,
            )) {
              throw UserException(LocaleKeys.transactionMessageNewAmount.tr());
            }
            final currency = _book.ofTransaction(transaction);
            transaction.amountMinor = _typedMinor(
              params.amount!,
              currency,
              stored: currency == oldCurrency ? transaction.amountMinor : null,
            );
          }

          // * Update category jika ada
          if (params.categoryUlid != null) {
            final category = _findCategory(params.categoryUlid!);

            if (category == null) {
              throw UserException(
                LocaleKeys.transactionMessageCategoryNotFound.tr(),
              );
            }

            if (_isKindMismatch(category, params.type)) {
              throw UserException(
                LocaleKeys.transactionMessageKindMismatch.tr(),
              );
            }

            transaction.category.target = category;
          } else if (params.type != null &&
              oldCategory != null &&
              oldCategory.categoryType != params.type) {
            // * Arah diganti tanpa kategori baru: kategori lama tidak cocok lagi
            transaction.category.target = null;
          }

          final newDirection =
              params.categoryUlid != null || params.type != null
              ? _resolveDirection(transaction.category.target, params.type)
              : oldDirection;
          transaction.type = newDirection.index;

          transaction.updatedAt = DateTime.now();
          _box.put(transaction);

          logInfo('Transaksi berhasil diperbarui');
          return Success(
            message: LocaleKeys.transactionMessageUpdated.tr(),
            data: transaction,
          );
        });
      },
      (error, stackTrace) {
        logError('Gagal memperbarui transaksi', error, stackTrace);
        return Failure(
          message: error is UserException
              ? error.message
              : LocaleKeys.transactionMessageUpdateFailed.tr(),
        );
      },
    );
  }

  @override
  TaskEither<Failure, ActionSuccess> deleteTransaction({required String ulid}) {
    return TaskEither.tryCatch(
      () async {
        logService('Hapus transaksi', ulid);

        return _storage.store.runInTransaction(TxMode.write, () {
          final transaction = _findTransaction(ulid);

          if (transaction == null) {
            throw UserException(LocaleKeys.transactionMessageNotFound.tr());
          }

          transaction.deletedAt = transaction.updatedAt = DateTime.now();
          _box.put(transaction);
          logInfo('Transaksi berhasil dihapus');

          return ActionSuccess(
            message: LocaleKeys.transactionMessageDeleted.tr(),
          );
        });
      },
      (error, stackTrace) {
        logError('Gagal menghapus transaksi', error, stackTrace);
        return Failure(
          message: error is UserException
              ? error.message
              : LocaleKeys.transactionMessageDeleteFailed.tr(),
        );
      },
    );
  }

  @override
  TaskEither<Failure, Success<StatisticSummary>> getStatisticSummary(
    GetStatisticParams params,
  ) {
    return TaskEither.tryCatch(
      () async {
        logService(
          'Ambil ringkasan statistik',
          'mulai: ${params.startDate}, akhir: ${params.endDate}',
        );

        // * Query transactions within date range (tanggal efektif, NEW-3)
        final live = Transaction_.deletedAt.isNull();
        final inRange = effectiveDateCondition(
          from: params.startDate,
          to: params.endDate,
        );
        final queryBuilder = _box.query(
          inRange == null ? live : live.and(inRange),
        );

        final builtQuery = queryBuilder.build();
        final transactions = builtQuery.find();
        builtQuery.close();

        // * Group transactions by category and type
        final Map<String?, List<Transaction>> incomeByCategory = {};
        final Map<String?, List<Transaction>> expenseByCategory = {};

        for (final transaction in transactions) {
          final category = transaction.category.target;
          final categoryUlid = category?.ulid;

          // * Kelompokkan sesuai arah yang sama dengan perhitungan saldo
          if (transaction.direction == CategoryType.income) {
            incomeByCategory.putIfAbsent(categoryUlid, () => []);
            incomeByCategory[categoryUlid]!.add(transaction);
          } else {
            expenseByCategory.putIfAbsent(categoryUlid, () => []);
            expenseByCategory[categoryUlid]!.add(transaction);
          }
        }

        // * Dijumlah dalam satuan terkecil per mata uang, baru dikonversi
        final book = _book;
        final rates = _rates?.call();
        MoneyTotal totalOf(Iterable<Transaction> rows) {
          final bag = MoneyBag();
          for (final t in rows) {
            bag.add(book.ofTransaction(t), t.amountMinor!);
          }
          return bag.total(book.main, rates);
        }

        List<CategorySummary> summariesOf(
          Map<String?, List<Transaction>> byCategory,
        ) => [
          for (final rows in byCategory.values)
            () {
              final total = totalOf(rows);
              return CategorySummary(
                category: rows.first.category.target,
                total: total,
                totalAmount: total.amount ?? 0,
                transactionCount: rows.length,
              );
            }(),
        ];

        final incomeSummaries = summariesOf(incomeByCategory);
        final expenseSummaries = summariesOf(expenseByCategory);
        final income = totalOf(incomeByCategory.values.expand((e) => e));
        final expense = totalOf(expenseByCategory.values.expand((e) => e));
        final totalIncome = income.amount ?? 0;
        final totalExpense = expense.amount ?? 0;

        // * Calculate percentages and sort by amount descending
        final incomeWithPercentage = incomeSummaries.map((summary) {
          final percentage = totalIncome > 0
              ? (summary.totalAmount / totalIncome) * 100
              : 0.0;
          return summary.copyWithPercentage(percentage);
        }).toList()..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));

        final expenseWithPercentage = expenseSummaries.map((summary) {
          final percentage = totalExpense > 0
              ? (summary.totalAmount / totalExpense) * 100
              : 0.0;
          return summary.copyWithPercentage(percentage);
        }).toList()..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));

        final summary = StatisticSummary(
          income: income,
          expense: expense,
          totalIncome: totalIncome,
          totalExpense: totalExpense,
          incomeSummaries: incomeWithPercentage,
          expenseSummaries: expenseWithPercentage,
        );

        logInfo('Ringkasan statistik diambil');

        return Success(
          message: 'Ringkasan statistik berhasil diambil',
          data: summary,
        );
      },
      (error, stackTrace) {
        logError('Gagal mengambil ringkasan statistik', error, stackTrace);
        return Failure(
          message: LocaleKeys.transactionMessageStatisticFailed.tr(),
        );
      },
    );
  }
}
