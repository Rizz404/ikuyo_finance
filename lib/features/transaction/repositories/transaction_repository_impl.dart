import 'package:fpdart/fpdart.dart' hide Order;
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/core/id/entity_id.dart';
import 'package:ikuyo_finance/core/currency/utils/stored_currency.dart';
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

const _kindMismatchMessage = 'Jenis transaksi harus sama dengan jenis kategori';

class TransactionRepositoryImpl implements TransactionRepository {
  final ObjectBoxStorage _storage;

  const TransactionRepositoryImpl(this._storage);

  Box<Transaction> get _box => _storage.box<Transaction>();
  Box<Asset> get _assetBox => _storage.box<Asset>();
  Box<Category> get _categoryBox => _storage.box<Category>();

  int get _digits => storedCurrency(_storage.store).decimalDigits;
  int _toMinor(double amount) => amountToMinor(amount, _digits);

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
            throw Exception('Aset tidak ditemukan');
          }

          // * Tanpa tanggal pilihan: tanggal tercatat = saat dibuat (F6)
          final recordedAt = DateTime.now();
          final date = params.transactionDate ?? recordedAt;
          final transaction = Transaction(
            amountMinor: params.amountMinor ?? _toMinor(params.amount),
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
              throw Exception('Kategori tidak ditemukan');
            }

            if (_isKindMismatch(category, params.type)) {
              throw Exception(_kindMismatchMessage);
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
            message: 'Transaksi berhasil dibuat',
            data: transaction,
          );
        });
      },
      (error, stackTrace) {
        logError('Gagal membuat transaksi', error, stackTrace);
        return Failure(
          message:
              error.toString().contains('tidak ditemukan') ||
                  error.toString().contains(_kindMismatchMessage)
              ? error.toString()
              : 'Gagal membuat transaksi. Silakan coba lagi.',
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

        final result = _createMany(paramsList, rejectKindMismatch: true);
        final failedTransactions = result.failedTransactions;
        final message = failedTransactions.isEmpty
            ? '${result.successfulTransactions.length} transaksi berhasil dibuat'
            : '${result.successfulTransactions.length} berhasil, ${failedTransactions.length} gagal';

        return Success(message: message, data: result);
      },
      (error, stackTrace) {
        logError('Gagal membuat banyak transaksi', error, stackTrace);
        return Failure(message: 'Gagal membuat transaksi. Silakan coba lagi.');
      },
    );
  }

  // * Jalur scheduler: template lama yang jenisnya beda tetap dibukukan, lalu
  // * ditandai pemeriksa data, supaya jadwalnya tidak gagal diam-diam
  @override
  BulkCreateResult createManyTransactionsSync(
    List<CreateTransactionParams> paramsList,
  ) => _createMany(paramsList, rejectKindMismatch: false);

  @override
  bool transactionExistsSync(String ulid) =>
      _box.query(Transaction_.ulid.equals(ulid)).countAndClose() > 0;

  BulkCreateResult _createMany(
    List<CreateTransactionParams> paramsList, {
    required bool rejectKindMismatch,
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
                errorMessage: 'Aset tidak ditemukan',
                index: i,
              ),
            );
            continue;
          }

          // * Tanpa tanggal pilihan: tanggal tercatat = saat dibuat (F6)
          final recordedAt = DateTime.now();
          final date = params.transactionDate ?? recordedAt;
          final recurring = params.recurring;
          final transaction = Transaction(
            ulid: recurring == null
                ? null
                : recurringTransactionId(
                    recurring.itemUlid,
                    recurring.scheduledFor,
                  ),
            recurringItemUlid: recurring?.itemUlid,
            scheduledFor: recurring?.scheduledFor,
            amountMinor: params.amountMinor ?? _toMinor(params.amount),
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
                  errorMessage: 'Kategori tidak ditemukan',
                  index: i,
                ),
              );
              continue;
            }

            if (rejectKindMismatch && _isKindMismatch(category, params.type)) {
              failedTransactions.add(
                BulkCreateFailure(
                  params: params,
                  errorMessage: _kindMismatchMessage,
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

        // * Amount range filter
        final min = params.minAmount;
        final max = params.maxAmount;
        if (min != null) {
          conditions.add(
            Transaction_.amountMinor.greaterOrEqual(_toMinor(min)),
          );
        }
        if (max != null) {
          conditions.add(Transaction_.amountMinor.lessOrEqual(_toMinor(max)));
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
        return Failure(
          message: 'Gagal mengambil transaksi. Silakan coba lagi.',
        );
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
          throw Exception('Transaksi tidak ditemukan');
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
          message: error.toString().contains('tidak ditemukan')
              ? 'Transaksi tidak ditemukan'
              : 'Gagal mengambil transaksi. Silakan coba lagi.',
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
            throw Exception('Transaksi tidak ditemukan');
          }

          final oldCategory = transaction.category.target;
          final oldDirection = transaction.direction;

          // * Update fields jika ada
          if (params.amount != null) {
            transaction.amountMinor = _toMinor(params.amount!);
          }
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
              throw Exception('Aset tidak ditemukan');
            }

            transaction.asset.target = newAsset;
          }

          // * Update category jika ada
          if (params.categoryUlid != null) {
            final category = _findCategory(params.categoryUlid!);

            if (category == null) {
              throw Exception('Kategori tidak ditemukan');
            }

            if (_isKindMismatch(category, params.type)) {
              throw Exception(_kindMismatchMessage);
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
            message: 'Transaksi berhasil diperbarui',
            data: transaction,
          );
        });
      },
      (error, stackTrace) {
        logError('Gagal memperbarui transaksi', error, stackTrace);
        return Failure(
          message:
              error.toString().contains('tidak ditemukan') ||
                  error.toString().contains(_kindMismatchMessage)
              ? error.toString()
              : 'Gagal memperbarui transaksi. Silakan coba lagi.',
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
            throw Exception('Transaksi tidak ditemukan');
          }

          transaction.deletedAt = transaction.updatedAt = DateTime.now();
          _box.put(transaction);
          logInfo('Transaksi berhasil dihapus');

          return const ActionSuccess(message: 'Transaksi berhasil dihapus');
        });
      },
      (error, stackTrace) {
        logError('Gagal menghapus transaksi', error, stackTrace);
        return Failure(
          message: error.toString().contains('tidak ditemukan')
              ? 'Transaksi tidak ditemukan'
              : 'Gagal menghapus transaksi. Silakan coba lagi.',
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

        // * Calculate totals (dijumlah dalam satuan terkecil)
        final digits = _digits;
        int totalOf(List<Transaction> rows) =>
            rows.fold(0, (sum, t) => sum + t.amountMinor!);
        var incomeMinor = 0;
        var expenseMinor = 0;

        // * Build income summaries
        final incomeSummaries = <CategorySummary>[];
        for (final entry in incomeByCategory.entries) {
          final categoryTransactions = entry.value;
          final total = totalOf(categoryTransactions);
          incomeMinor += total;

          incomeSummaries.add(
            CategorySummary(
              category: categoryTransactions.first.category.target,
              totalAmount: minorToAmount(total, digits),
              transactionCount: categoryTransactions.length,
            ),
          );
        }

        // * Build expense summaries
        final expenseSummaries = <CategorySummary>[];
        for (final entry in expenseByCategory.entries) {
          final categoryTransactions = entry.value;
          final total = totalOf(categoryTransactions);
          expenseMinor += total;

          expenseSummaries.add(
            CategorySummary(
              category: categoryTransactions.first.category.target,
              totalAmount: minorToAmount(total, digits),
              transactionCount: categoryTransactions.length,
            ),
          );
        }

        final totalIncome = minorToAmount(incomeMinor, digits);
        final totalExpense = minorToAmount(expenseMinor, digits);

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
          message: 'Gagal mengambil ringkasan statistik. Silakan coba lagi.',
        );
      },
    );
  }
}
