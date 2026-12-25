import 'package:fpdart/fpdart.dart' hide Order;
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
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

// * Helper untuk menghitung balance adjustment berdasarkan arah transaksi
double _getBalanceAdjustment(double amount, CategoryType direction) {
  return direction == CategoryType.expense ? -amount : amount;
}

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

  @override
  TaskEither<Failure, Success<Transaction>> createTransaction(
    CreateTransactionParams params,
  ) {
    return TaskEither.tryCatch(
      () async {
        logService('Buat transaksi', 'aset: ${params.assetUlid}');

        // * Transaksi & saldo ditulis atomik dalam satu transaksi ObjectBox
        return _storage.store.runInTransaction(TxMode.write, () {
          // * Get asset (required)
          final asset = _assetBox
              .query(Asset_.ulid.equals(params.assetUlid))
              .build()
              .findFirst();

          if (asset == null) {
            throw Exception('Aset tidak ditemukan');
          }

          // * Tanpa tanggal pilihan: tanggal tercatat = saat dibuat (F6)
          final recordedAt = DateTime.now();
          final transaction = Transaction(
            amount: params.amount,
            transactionDate: params.transactionDate ?? recordedAt,
            description: params.description,
            imagePath: params.imagePath,
            createdAt: recordedAt,
            updatedAt: recordedAt,
          );

          transaction.asset.target = asset;

          // * Set category jika ada
          if (params.categoryUlid != null) {
            final category = _categoryBox
                .query(Category_.ulid.equals(params.categoryUlid!))
                .build()
                .findFirst();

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

          // * Update asset balance berdasarkan arah transaksi
          // * Income: +amount, Expense: -amount
          final balanceAdjustment = _getBalanceAdjustment(
            params.amount,
            direction,
          );
          asset.balance += balanceAdjustment;
          asset.updatedAt = DateTime.now();
          _assetBox.put(asset);

          logInfo('Transaksi berhasil dibuat, saldo aset diperbarui');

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

  BulkCreateResult _createMany(
    List<CreateTransactionParams> paramsList, {
    required bool rejectKindMismatch,
  }) {
    return _storage.store.runInTransaction(TxMode.write, () {
      final List<Transaction> successfulTransactions = [];
      final List<BulkCreateFailure> failedTransactions = [];
      final Map<String, Asset> modifiedAssets = {};

      for (int i = 0; i < paramsList.length; i++) {
        final params = paramsList[i];

        try {
          // * Get asset (required)
          final asset =
              modifiedAssets[params.assetUlid] ??
              _assetBox
                  .query(Asset_.ulid.equals(params.assetUlid))
                  .build()
                  .findFirst();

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
          final transaction = Transaction(
            amount: params.amount,
            transactionDate: params.transactionDate ?? recordedAt,
            description: params.description,
            imagePath: params.imagePath,
            createdAt: recordedAt,
            updatedAt: recordedAt,
          );

          transaction.asset.target = asset;

          // * Set category jika ada
          if (params.categoryUlid != null) {
            final category = _categoryBox
                .query(Category_.ulid.equals(params.categoryUlid!))
                .build()
                .findFirst();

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

          // * Update asset balance
          final balanceAdjustment = _getBalanceAdjustment(
            params.amount,
            direction,
          );
          asset.balance += balanceAdjustment;
          asset.updatedAt = DateTime.now();

          // * Track modified asset
          modifiedAssets[params.assetUlid] = asset;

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

      // * Save all modified assets at once
      if (modifiedAssets.isNotEmpty) {
        _assetBox.putMany(modifiedAssets.values.toList());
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
          'cursor: ${params.cursor}, limit: ${params.limit}, cari: ${params.searchQuery}, urutkan: ${params.sortBy}',
        );

        // * Build conditions list
        final List<Condition<Transaction>> conditions = [];

        // * Date range filter: tanggal efektif (transactionDate ?? createdAt)
        final dateCondition = effectiveDateCondition(
          from: params.startDate,
          to: params.endDate,
        );
        if (dateCondition != null) conditions.add(dateCondition);

        // * Amount range filter
        if (params.minAmount != null && params.maxAmount != null) {
          conditions.add(
            Transaction_.amount.between(params.minAmount!, params.maxAmount!),
          );
        } else if (params.minAmount != null) {
          conditions.add(Transaction_.amount.greaterOrEqual(params.minAmount!));
        } else if (params.maxAmount != null) {
          conditions.add(Transaction_.amount.lessOrEqual(params.maxAmount!));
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
        QueryBuilder<Transaction> queryBuilder;
        if (conditions.isNotEmpty) {
          Condition<Transaction> combinedCondition = conditions.first;
          for (int i = 1; i < conditions.length; i++) {
            combinedCondition = combinedCondition.and(conditions[i]);
          }
          queryBuilder = _box.query(combinedCondition);
        } else {
          queryBuilder = _box.query();
        }

        // * Apply sorting based on sortBy parameter
        final orderFlags = params.sortOrder == SortOrder.descending
            ? Order.descending
            : 0;

        switch (params.sortBy) {
          case TransactionSortBy.amount:
            queryBuilder.order(Transaction_.amount, flags: orderFlags);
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

        final transaction = _box
            .query(Transaction_.ulid.equals(ulid))
            .build()
            .findFirst();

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
          final transaction = _box
              .query(Transaction_.ulid.equals(params.ulid))
              .build()
              .findFirst();

          if (transaction == null) {
            throw Exception('Transaksi tidak ditemukan');
          }

          final oldAmount = transaction.amount;
          final oldAsset = transaction.asset.target;
          final oldCategory = transaction.category.target;
          final oldDirection = transaction.direction;

          // * Update fields jika ada
          if (params.amount != null) transaction.amount = params.amount!;
          if (params.transactionDate != null) {
            transaction.transactionDate = params.transactionDate;
          }
          if (params.description != null) {
            transaction.description = params.description;
          }
          if (params.imagePath != null) {
            transaction.imagePath = params.imagePath;
          }

          // * Update asset jika ada
          Asset? newAsset;
          if (params.assetUlid != null) {
            newAsset = _assetBox
                .query(Asset_.ulid.equals(params.assetUlid!))
                .build()
                .findFirst();

            if (newAsset == null) {
              throw Exception('Aset tidak ditemukan');
            }

            transaction.asset.target = newAsset;
          }

          // * Update category jika ada
          if (params.categoryUlid != null) {
            final category = _categoryBox
                .query(Category_.ulid.equals(params.categoryUlid!))
                .build()
                .findFirst();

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

          // * Handle balance updates
          final amountChanged =
              params.amount != null && params.amount != oldAmount;
          final assetChanged =
              newAsset != null && newAsset.ulid != oldAsset?.ulid;
          final directionChanged = newDirection != oldDirection;

          // * Calculate old and new balance adjustments
          final oldBalanceAdjustment = _getBalanceAdjustment(
            oldAmount,
            oldDirection,
          );
          final newBalanceAdjustment = _getBalanceAdjustment(
            transaction.amount,
            newDirection,
          );

          if (assetChanged && oldAsset != null) {
            // * Revert old asset balance (undo old adjustment)
            oldAsset.balance -= oldBalanceAdjustment;
            oldAsset.updatedAt = DateTime.now();
            _assetBox.put(oldAsset);

            // * Apply to new asset
            newAsset.balance += newBalanceAdjustment;
            newAsset.updatedAt = DateTime.now();
            _assetBox.put(newAsset);
          } else if ((amountChanged || directionChanged) && oldAsset != null) {
            // * Same asset, different amount or category: adjust by difference
            final difference = newBalanceAdjustment - oldBalanceAdjustment;
            oldAsset.balance += difference;
            oldAsset.updatedAt = DateTime.now();
            _assetBox.put(oldAsset);
          }

          transaction.updatedAt = DateTime.now();
          _box.put(transaction);

          logInfo('Transaksi berhasil diperbarui, saldo aset diperbarui');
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
          final transaction = _box
              .query(Transaction_.ulid.equals(ulid))
              .build()
              .findFirst();

          if (transaction == null) {
            throw Exception('Transaksi tidak ditemukan');
          }

          // * Revert asset balance (undo the original adjustment)
          final asset = transaction.asset.target;
          if (asset != null) {
            final balanceAdjustment = _getBalanceAdjustment(
              transaction.amount,
              transaction.direction,
            );
            asset.balance -= balanceAdjustment;
            asset.updatedAt = DateTime.now();
            _assetBox.put(asset);
          }

          _box.remove(transaction.id);
          logInfo('Transaksi berhasil dihapus, saldo aset dikembalikan');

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
        final queryBuilder = _box.query(
          effectiveDateCondition(from: params.startDate, to: params.endDate),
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

        // * Calculate totals
        double totalIncome = 0;
        double totalExpense = 0;

        // * Build income summaries
        final incomeSummaries = <CategorySummary>[];
        for (final entry in incomeByCategory.entries) {
          final categoryTransactions = entry.value;
          final total = categoryTransactions.fold<double>(
            0,
            (sum, t) => sum + t.amount,
          );
          totalIncome += total;

          incomeSummaries.add(
            CategorySummary(
              category: categoryTransactions.first.category.target,
              totalAmount: total,
              transactionCount: categoryTransactions.length,
            ),
          );
        }

        // * Build expense summaries
        final expenseSummaries = <CategorySummary>[];
        for (final entry in expenseByCategory.entries) {
          final categoryTransactions = entry.value;
          final total = categoryTransactions.fold<double>(
            0,
            (sum, t) => sum + t.amount,
          );
          totalExpense += total;

          expenseSummaries.add(
            CategorySummary(
              category: categoryTransactions.first.category.target,
              totalAmount: total,
              transactionCount: categoryTransactions.length,
            ),
          );
        }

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

        logInfo(
          'Ringkasan statistik diambil: pemasukan=${summary.totalIncome}, pengeluaran=${summary.totalExpense}',
        );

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
