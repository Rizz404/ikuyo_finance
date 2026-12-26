import 'package:easy_localization/easy_localization.dart'
    show StringTranslateExtension;
import 'package:ikuyo_finance/core/wrapper/user_exception.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:fpdart/fpdart.dart' hide Order;
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_book.dart';
import 'package:ikuyo_finance/core/currency/utils/money.dart';
import 'package:ikuyo_finance/core/storage/query_extensions.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';
import 'package:ikuyo_finance/core/wrapper/failure.dart';
import 'package:ikuyo_finance/core/wrapper/success.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/budget/models/budget_progress.dart';
import 'package:ikuyo_finance/features/budget/models/create_budget_params.dart';
import 'package:ikuyo_finance/features/budget/models/get_budgets_params.dart';
import 'package:ikuyo_finance/features/budget/models/update_budget_params.dart';
import 'package:ikuyo_finance/features/budget/repositories/budget_repository.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction_effective_date.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

class BudgetRepositoryImpl implements BudgetRepository {
  final ObjectBoxStorage _storage;

  final RateReader? _rates;

  const BudgetRepositoryImpl(this._storage, [this._rates]);

  CurrencyBook get _book => CurrencyBook.read(_storage.store);

  Box<Budget> get _box => _storage.box<Budget>();
  Box<Category> get _categoryBox => _storage.box<Category>();

  Budget? _findBudget(String ulid) => _box
      .query(Budget_.ulid.equals(ulid).and(Budget_.deletedAt.isNull()))
      .findFirstAndClose();

  Category? _findCategory(String ulid) => _categoryBox
      .query(Category_.ulid.equals(ulid).and(Category_.deletedAt.isNull()))
      .findFirstAndClose();

  // * Periode kustom wajib punya tanggal mulai & akhir berurutan (AAOB-8)
  void _ensureValidRange(BudgetPeriod period, DateTime? start, DateTime? end) {
    if (period != BudgetPeriod.custom) return;
    if (start == null || end == null) {
      throw UserException(LocaleKeys.budgetMessageCustomDates.tr());
    }
    if (end.isBefore(start)) {
      throw UserException(LocaleKeys.budgetMessageEndBeforeStart.tr());
    }
  }

  int _toMinor(double amount, CurrencyCode code) =>
      amountToMinor(amount, CurrencyBook.digits(code));

  // * Limit wajib positif & finite agar progres tidak membagi nol (AAOB-5).
  // * Nilai yang menjadi nol dalam satuan terkecil juga ditolak
  int _validLimitMinor(double limit, CurrencyCode code) {
    final minor = limit.isFinite ? _toMinor(limit, code) : 0;
    if (minor <= 0) {
      throw UserException(LocaleKeys.budgetMessageLimitPositive.tr());
    }
    return minor;
  }

  @override
  TaskEither<Failure, Success<Budget>> createBudget(CreateBudgetParams params) {
    return TaskEither.tryCatch(
      () async {
        logService('Buat anggaran', 'kategori: ${params.categoryUlid}');

        // * Get category
        final category = _findCategory(params.categoryUlid);

        if (category == null) {
          throw UserException(LocaleKeys.budgetMessageCategoryNotFound.tr());
        }

        _ensureValidRange(params.period, params.startDate, params.endDate);
        final currency = params.currency ?? _book.main;
        final limit = _validLimitMinor(params.amountLimit, currency);

        final budget = Budget(
          amountLimitMinor: limit,
          currency: currency.name,
          period: params.period.index,
          startDate: params.startDate,
          endDate: params.endDate,
        );

        budget.category.target = category;

        _box.put(budget);
        logInfo('Anggaran berhasil dibuat');

        return Success(
          message: LocaleKeys.budgetMessageCreated.tr(),
          data: budget,
        );
      },
      (error, stackTrace) {
        logError('Gagal membuat anggaran', error, stackTrace);
        return Failure(
          message: error is UserException
              ? error.message
              : LocaleKeys.budgetMessageCreateFailed.tr(),
        );
      },
    );
  }

  @override
  TaskEither<Failure, SuccessCursor<Budget>> getBudgets(
    GetBudgetsParams params,
  ) {
    return TaskEither.tryCatch(
      () async {
        logService(
          'Ambil anggaran',
          'cursor: ${params.cursor}, limit: ${params.limit}, urutkan: ${params.sortBy}',
        );

        // * Build conditions list
        final List<Condition<Budget>> conditions = [Budget_.deletedAt.isNull()];

        // * Filter by period
        if (params.period != null) {
          conditions.add(Budget_.period.equals(params.period!.index));
        }

        // * Filter batas. Data campuran dibandingkan menurut nilai konversi
        final min = params.minAmountLimit;
        final max = params.maxAmountLimit;
        final book = _book;
        final byAmount =
            min != null ||
            max != null ||
            params.sortBy == BudgetSortBy.amountLimit;
        final mixed =
            byAmount &&
            _box.getAll().any(
              (b) => b.deletedAt == null && book.ofBudget(b) != book.main,
            );
        if (min != null && !mixed) {
          conditions.add(
            Budget_.amountLimitMinor.greaterOrEqual(_toMinor(min, book.main)),
          );
        }
        if (max != null && !mixed) {
          conditions.add(
            Budget_.amountLimitMinor.lessOrEqual(_toMinor(max, book.main)),
          );
        }

        // * Start date range filter
        if (params.startDateFrom != null && params.startDateTo != null) {
          conditions.add(
            Budget_.startDate.betweenDate(
              params.startDateFrom!,
              params.startDateTo!,
            ),
          );
        } else if (params.startDateFrom != null) {
          conditions.add(
            Budget_.startDate.greaterOrEqualDate(params.startDateFrom!),
          );
        } else if (params.startDateTo != null) {
          conditions.add(
            Budget_.startDate.lessOrEqualDate(params.startDateTo!),
          );
        }

        // * End date range filter
        if (params.endDateFrom != null && params.endDateTo != null) {
          conditions.add(
            Budget_.endDate.betweenDate(params.endDateFrom!, params.endDateTo!),
          );
        } else if (params.endDateFrom != null) {
          conditions.add(
            Budget_.endDate.greaterOrEqualDate(params.endDateFrom!),
          );
        } else if (params.endDateTo != null) {
          conditions.add(Budget_.endDate.lessOrEqualDate(params.endDateTo!));
        }

        // * Filter kategori lewat id relasi di dalam query (P03)
        if (params.categoryUlid != null) {
          final categoryId = _categoryBox
              .query(
                Category_.ulid
                    .equals(params.categoryUlid!)
                    .and(Category_.deletedAt.isNull()),
              )
              .findIdsAndClose()
              .firstOrNull;
          conditions.add(Budget_.category.equals(categoryId ?? -1));
        }

        // * Build query with conditions
        Condition<Budget> combinedCondition = conditions.first;
        for (int i = 1; i < conditions.length; i++) {
          combinedCondition = combinedCondition.and(conditions[i]);
        }
        final queryBuilder = _box.query(combinedCondition);

        // * Cari nama kategori lewat link relasi (case-insensitive)
        if (params.searchQuery != null && params.searchQuery!.isNotEmpty) {
          queryBuilder.link(
            Budget_.category,
            Category_.name.contains(params.searchQuery!, caseSensitive: false),
          );
        }

        // * Apply sorting based on sortBy parameter
        final orderFlags = params.sortOrder == BudgetSortOrder.descending
            ? Order.descending
            : 0;

        switch (params.sortBy) {
          case BudgetSortBy.amountLimit:
            queryBuilder.order(Budget_.amountLimitMinor, flags: orderFlags);
            break;
          case BudgetSortBy.startDate:
            queryBuilder.order(Budget_.startDate, flags: orderFlags);
            break;
          case BudgetSortBy.endDate:
            queryBuilder.order(Budget_.endDate, flags: orderFlags);
            break;
          case BudgetSortBy.createdAt:
            queryBuilder.order(Budget_.createdAt, flags: orderFlags);
            break;
        }

        // * Halaman langsung dari query + 1 baris look-ahead (P03)
        final offset = params.cursor != null
            ? int.tryParse(params.cursor!) ?? 0
            : 0;
        final results = mixed
            ? arrangeByAmount(
                queryBuilder.findAndClose(),
                currencyOf: book.ofBudget,
                minorOf: (b) => b.amountLimitMinor!,
                main: book.main,
                rates: _rates?.call(),
                min: min,
                max: max,
                descending: params.sortBy == BudgetSortBy.amountLimit
                    ? params.sortOrder == BudgetSortOrder.descending
                    : null,
                tieBreak: (a, b) => a.id.compareTo(b.id),
              ).skip(offset).take(params.limit + 1).toList()
            : queryBuilder.findPageAndClose(
                offset: offset,
                limit: params.limit + 1,
              );

        final hasMore = results.length > params.limit;
        final budgets = hasMore ? results.sublist(0, params.limit) : results;

        final cursorInfo = CursorInfo(
          nextCursor: hasMore ? (offset + params.limit).toString() : '',
          hasNextPage: hasMore,
          perPage: params.limit,
        );

        logInfo('Anggaran diambil: ${budgets.length}, adaLagi: $hasMore');

        return SuccessCursor(
          message: 'Anggaran berhasil diambil',
          data: budgets,
          cursor: cursorInfo,
        );
      },
      (error, stackTrace) {
        logError('Gagal mengambil anggaran', error, stackTrace);
        return Failure(message: LocaleKeys.budgetMessageLoadFailed.tr());
      },
    );
  }

  @override
  TaskEither<Failure, Success<Budget>> getBudgetById({required String ulid}) {
    return TaskEither.tryCatch(
      () async {
        logService('Ambil anggaran berdasarkan id', ulid);

        final budget = _findBudget(ulid);

        if (budget == null) {
          throw UserException(LocaleKeys.budgetMessageNotFound.tr());
        }

        logInfo('Anggaran berhasil diambil');
        return Success(message: 'Anggaran berhasil diambil', data: budget);
      },
      (error, stackTrace) {
        logError('Gagal mengambil anggaran berdasarkan id', error, stackTrace);
        return Failure(
          message: error is UserException
              ? error.message
              : LocaleKeys.budgetMessageLoadFailed.tr(),
        );
      },
    );
  }

  @override
  TaskEither<Failure, Success<Budget>> updateBudget(UpdateBudgetParams params) {
    return TaskEither.tryCatch(
      () async {
        logService('Perbarui anggaran', params.ulid);

        final budget = _findBudget(params.ulid);

        if (budget == null) {
          throw UserException(LocaleKeys.budgetMessageNotFound.tr());
        }

        final current = _book.ofBudget(budget);
        final currency = params.currency ?? current;
        // * Batas lama tidak boleh berganti arti diam-diam
        if (currency != current && params.amountLimit == null) {
          throw UserException(LocaleKeys.budgetMessageNewLimit.tr());
        }

        // * Update fields jika ada
        budget.currency = currency.name;
        if (params.amountLimit != null) {
          budget.amountLimitMinor = _validLimitMinor(
            params.amountLimit!,
            currency,
          );
        }
        if (params.period != null) budget.period = params.period!.index;
        if (params.startDate != null) budget.startDate = params.startDate;
        if (params.endDate != null) budget.endDate = params.endDate;
        // * Pindah dari kustom tanpa tanggal baru: buang rentang lama (AAOB-8)
        if (params.period != null &&
            params.period != BudgetPeriod.custom &&
            params.startDate == null &&
            params.endDate == null) {
          budget.startDate = null;
          budget.endDate = null;
        }
        _ensureValidRange(
          budget.budgetPeriod,
          budget.startDate,
          budget.endDate,
        );

        // * Update category jika ada
        if (params.categoryUlid != null) {
          final category = _findCategory(params.categoryUlid!);

          if (category == null) {
            throw UserException(LocaleKeys.budgetMessageCategoryNotFound.tr());
          }

          budget.category.target = category;
        }

        budget.updatedAt = DateTime.now();
        _box.put(budget);

        logInfo('Anggaran berhasil diperbarui');
        return Success(
          message: LocaleKeys.budgetMessageUpdated.tr(),
          data: budget,
        );
      },
      (error, stackTrace) {
        logError('Gagal memperbarui anggaran', error, stackTrace);
        return Failure(
          message: error is UserException
              ? error.message
              : LocaleKeys.budgetMessageUpdateFailed.tr(),
        );
      },
    );
  }

  @override
  TaskEither<Failure, ActionSuccess> deleteBudget({required String ulid}) {
    return TaskEither.tryCatch(
      () async {
        logService('Hapus anggaran', ulid);

        final budget = _findBudget(ulid);

        if (budget == null) {
          throw UserException(LocaleKeys.budgetMessageNotFound.tr());
        }

        budget.deletedAt = budget.updatedAt = DateTime.now();
        _box.put(budget);
        logInfo('Anggaran berhasil dihapus');

        return ActionSuccess(message: LocaleKeys.budgetMessageDeleted.tr());
      },
      (error, stackTrace) {
        logError('Gagal menghapus anggaran', error, stackTrace);
        return Failure(
          message: error is UserException
              ? error.message
              : LocaleKeys.budgetMessageDeleteFailed.tr(),
        );
      },
    );
  }

  @override
  TaskEither<Failure, Success<BudgetProgress>> getBudgetProgress({
    required String ulid,
    DateTime? now,
  }) {
    return TaskEither.tryCatch(
      () async {
        final budget = _findBudget(ulid);
        if (budget == null) {
          throw UserException(LocaleKeys.budgetMessageNotFound.tr());
        }
        final progress = _computeProgressBatch([budget], now ?? DateTime.now());
        return Success(data: progress[budget.ulid]!);
      },
      (error, stackTrace) {
        logError('Gagal menghitung realisasi anggaran', error, stackTrace);
        return Failure(
          message: error is UserException
              ? error.message
              : LocaleKeys.budgetMessageSpentFailed.tr(),
        );
      },
    );
  }

  @override
  TaskEither<Failure, Success<Map<String, BudgetProgress>>> getBudgetsProgress({
    required List<Budget> budgets,
    DateTime? now,
  }) {
    return TaskEither.tryCatch(
      () async =>
          Success(data: _computeProgressBatch(budgets, now ?? DateTime.now())),
      (error, stackTrace) {
        logError('Gagal menghitung realisasi anggaran', error, stackTrace);
        return Failure(message: LocaleKeys.budgetMessageSpentFailed.tr());
      },
    );
  }

  /// * spent = transaksi arah expense di [start, end) atas kategori anggaran
  ///   beserta seluruh turunannya; tanpa kategori = semua expense.
  /// * Tanggal efektif = transactionDate ?? createdAt (F6).
  /// * Dijumlah dalam satuan minor per mata uang aset, baru dikonversi ke
  ///   mata uang anggaran.
  /// * F7: satu panggilan berbagi kerja untuk semua anggaran — satu baca
  ///   mata uang, satu muat pohon kategori, satu query transaksi per rentang
  ///   periode berbeda. Tidak ada cache lintas panggilan, jadi setiap
  ///   refresh membaca ulang store (invalidasi deterministik).
  Map<String, BudgetProgress> _computeProgressBatch(
    List<Budget> budgets,
    DateTime now,
  ) {
    if (budgets.isEmpty) return const {};
    final book = _book;
    final rates = _rates?.call();

    // * Pohon kategori dimuat sekali, hanya bila ada anggaran berkategori
    final needsTree = budgets.any((b) => b.category.targetId != 0);
    final children = <int, List<int>>{};
    final known = <int>{};
    if (needsTree) {
      final live = _categoryBox
          .query(Category_.deletedAt.isNull())
          .findAndClose();
      for (final c in live) {
        known.add(c.id);
        final parentId = c.parent.targetId;
        if (parentId != 0) (children[parentId] ??= []).add(c.id);
      }
    }
    final descendantsOf = <int, Set<int>>{};
    Set<int>? categoryIdsOf(Budget b) {
      final rootId = b.category.targetId;
      // * Relasi kosong/menggantung = tanpa kategori (perilaku sebelumnya)
      if (rootId == 0 || !known.contains(rootId)) return null;
      return descendantsOf[rootId] ??= _descendantIds(rootId, children);
    }

    // * Satu query transaksi per rentang periode yang berbeda
    final expensesByRange = <BudgetPeriodRange, List<Transaction>>{};
    final result = <String, BudgetProgress>{};
    for (final budget in budgets) {
      final range = BudgetPeriodRange.of(budget, now: now);
      final expenses = expensesByRange[range] ??= _expensesIn(range);
      final categoryIds = categoryIdsOf(budget);

      final bag = MoneyBag();
      for (final t in expenses) {
        if (categoryIds != null && !categoryIds.contains(t.category.targetId)) {
          continue;
        }
        bag.add(book.ofTransaction(t), t.amountMinor!);
      }

      result[budget.ulid] = BudgetProgress.of(
        spent: bag.total(book.ofBudget(budget), rates),
        limitMinor: budget.amountLimitMinor!,
        period: range,
      );
    }
    return result;
  }

  /// Transaksi arah expense dengan tanggal efektif di [start, end)
  List<Transaction> _expensesIn(BudgetPeriodRange range) {
    // * Tanggal efektif = transactionDate ?? createdAt (F6)
    final inRange = effectiveDateCondition(
      from: range.start,
      to: range.end,
      toInclusive: false,
    )!;
    final transactions = _storage
        .box<Transaction>()
        .query(Transaction_.deletedAt.isNull().and(inRange))
        .findAndClose();
    return [
      for (final t in transactions)
        if (t.isExpense) t,
    ];
  }

  /// Kategori akar + semua turunan (lewat peta anak), aman terhadap siklus
  Set<int> _descendantIds(int rootId, Map<int, List<int>> children) {
    final result = <int>{rootId};
    final queue = <int>[rootId];
    while (queue.isNotEmpty) {
      for (final child in children[queue.removeLast()] ?? const <int>[]) {
        if (result.add(child)) queue.add(child);
      }
    }
    return result;
  }
}
