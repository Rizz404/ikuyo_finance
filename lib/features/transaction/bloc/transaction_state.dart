part of 'transaction_bloc.dart';

// * Status untuk read operations (fetch, load more)
enum TransactionStatus { initial, loading, loadingMore, success, failure }

// * Status untuk write operations (create, update, delete)
enum TransactionWriteStatus { initial, loading, success, failure }

// * Action type for write operations
enum TransactionWriteAction {
  none,
  create,
  bulkCreate,
  update,
  delete,
  batchDelete,
}

// * Result model untuk bulk create di state
class BulkCreateStateResult {
  final int successCount;
  final int failureCount;
  final List<String> failedReasons;

  const BulkCreateStateResult({
    required this.successCount,
    required this.failureCount,
    required this.failedReasons,
  });

  bool get hasFailures => failureCount > 0;
  bool get allSucceeded => failureCount == 0;
}

final class TransactionState extends Equatable {
  // * Read state
  final TransactionStatus status;
  final List<Transaction> transactions;
  final String? errorMessage;
  final bool hasReachedMax;
  final String? nextCursor;

  // * Month navigation state
  final DateTime currentMonth;

  // * Year navigation state (for monthly view)
  final int currentYear;

  // * Semua transaksi setahun, terpisah dari daftar harian yang berhalaman.
  // * initial berarti basi: tab Bulanan memuatnya lagi saat tampil
  final TransactionStatus yearStatus;
  final List<Transaction> yearTransactions;

  // * Filter state
  final String? currentAssetFilter;
  final String? currentCategoryFilter;
  final DateTime? currentStartDateFilter;
  final DateTime? currentEndDateFilter;
  final String? currentSearchQuery;
  final TransactionSortBy currentSortBy;
  final SortOrder currentSortOrder;
  final double? currentMinAmount;
  final double? currentMaxAmount;

  // * Write state (terpisah dari read)
  final TransactionWriteStatus writeStatus;
  final TransactionWriteAction writeAction;
  final String? writeSuccessMessage;
  final String? writeErrorMessage;
  final Transaction? lastCreatedTransaction;

  // * Bulk create state
  final BulkCreateStateResult? bulkCreateResult;

  TransactionState({
    this.status = TransactionStatus.initial,
    this.transactions = const [],
    this.errorMessage,
    this.hasReachedMax = false,
    this.nextCursor,
    DateTime? currentMonth,
    int? currentYear,
    this.yearStatus = TransactionStatus.initial,
    this.yearTransactions = const [],
    this.currentAssetFilter,
    this.currentCategoryFilter,
    this.currentStartDateFilter,
    this.currentEndDateFilter,
    this.currentSearchQuery,
    this.currentSortBy = TransactionSortBy.transactionDate,
    this.currentSortOrder = SortOrder.descending,
    this.currentMinAmount,
    this.currentMaxAmount,
    this.writeStatus = TransactionWriteStatus.initial,
    this.writeAction = TransactionWriteAction.none,
    this.writeSuccessMessage,
    this.writeErrorMessage,
    this.lastCreatedTransaction,
    this.bulkCreateResult,
  }) : currentMonth = currentMonth ?? DateTime.now(),
       currentYear = currentYear ?? DateTime.now().year;

  // * Factory constructors for cleaner state creation
  factory TransactionState.initial() => TransactionState();

  // * Computed properties
  bool get isLoading => status == TransactionStatus.loading;
  bool get isLoadingMore => status == TransactionStatus.loadingMore;
  bool get isWriting => writeStatus == TransactionWriteStatus.loading;

  // * Ada filter atau urutan yang berbeda dari bawaan
  bool get hasActiveFilters =>
      currentAssetFilter != null ||
      currentCategoryFilter != null ||
      _hasCustomDateRange ||
      currentSearchQuery != null ||
      currentMinAmount != null ||
      currentMaxAmount != null ||
      currentSortBy != TransactionSortBy.transactionDate ||
      currentSortOrder != SortOrder.descending;

  // * Rentang bulan atau tahun yang sedang dibuka bukan filter
  bool get _hasCustomDateRange {
    final start = currentStartDateFilter, end = currentEndDateFilter;
    // * Di luar state awal, tanggal yang dikosongkan berarti dipilih pengguna
    if (start == null || end == null) {
      return status != TransactionStatus.initial;
    }
    bool isRange(DateTime first, DateTime last) =>
        DateUtils.isSameDay(start, first) && DateUtils.isSameDay(end, last);
    final month = currentMonth;
    return !isRange(
          DateTime(month.year, month.month),
          DateTime(month.year, month.month + 1, 0),
        ) &&
        !isRange(DateTime(currentYear), DateTime(currentYear, 12, 31));
  }

  // * Get current params for refetching (useful for pagination)
  GetTransactionsParams get currentParams => GetTransactionsParams(
    cursor: nextCursor,
    assetUlid: currentAssetFilter,
    categoryUlid: currentCategoryFilter,
    startDate: currentStartDateFilter,
    endDate: currentEndDateFilter,
    searchQuery: currentSearchQuery,
    sortBy: currentSortBy,
    sortOrder: currentSortOrder,
    minAmount: currentMinAmount,
    maxAmount: currentMaxAmount,
  );

  TransactionState copyWith({
    TransactionStatus? status,
    List<Transaction>? transactions,
    String? Function()? errorMessage,
    bool? hasReachedMax,
    String? Function()? nextCursor,
    DateTime? currentMonth,
    int? currentYear,
    TransactionStatus? yearStatus,
    List<Transaction>? yearTransactions,
    String? Function()? currentAssetFilter,
    String? Function()? currentCategoryFilter,
    DateTime? Function()? currentStartDateFilter,
    DateTime? Function()? currentEndDateFilter,
    String? Function()? currentSearchQuery,
    TransactionSortBy? currentSortBy,
    SortOrder? currentSortOrder,
    double? Function()? currentMinAmount,
    double? Function()? currentMaxAmount,
    TransactionWriteStatus? writeStatus,
    TransactionWriteAction? writeAction,
    String? Function()? writeSuccessMessage,
    String? Function()? writeErrorMessage,
    Transaction? Function()? lastCreatedTransaction,
    BulkCreateStateResult? Function()? bulkCreateResult,
  }) {
    return TransactionState(
      status: status ?? this.status,
      transactions: transactions ?? this.transactions,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      nextCursor: nextCursor != null ? nextCursor() : this.nextCursor,
      currentMonth: currentMonth ?? this.currentMonth,
      currentYear: currentYear ?? this.currentYear,
      // * Daftar harian berganti: data atau filternya berubah
      yearStatus:
          yearStatus ??
          (transactions == null ? this.yearStatus : TransactionStatus.initial),
      yearTransactions: yearTransactions ?? this.yearTransactions,
      currentAssetFilter: currentAssetFilter != null
          ? currentAssetFilter()
          : this.currentAssetFilter,
      currentCategoryFilter: currentCategoryFilter != null
          ? currentCategoryFilter()
          : this.currentCategoryFilter,
      currentStartDateFilter: currentStartDateFilter != null
          ? currentStartDateFilter()
          : this.currentStartDateFilter,
      currentEndDateFilter: currentEndDateFilter != null
          ? currentEndDateFilter()
          : this.currentEndDateFilter,
      currentSearchQuery: currentSearchQuery != null
          ? currentSearchQuery()
          : this.currentSearchQuery,
      currentSortBy: currentSortBy ?? this.currentSortBy,
      currentSortOrder: currentSortOrder ?? this.currentSortOrder,
      currentMinAmount: currentMinAmount != null
          ? currentMinAmount()
          : this.currentMinAmount,
      currentMaxAmount: currentMaxAmount != null
          ? currentMaxAmount()
          : this.currentMaxAmount,
      writeStatus: writeStatus ?? this.writeStatus,
      writeAction: writeAction ?? this.writeAction,
      writeSuccessMessage: writeSuccessMessage != null
          ? writeSuccessMessage()
          : this.writeSuccessMessage,
      writeErrorMessage: writeErrorMessage != null
          ? writeErrorMessage()
          : this.writeErrorMessage,
      lastCreatedTransaction: lastCreatedTransaction != null
          ? lastCreatedTransaction()
          : this.lastCreatedTransaction,
      bulkCreateResult: bulkCreateResult != null
          ? bulkCreateResult()
          : this.bulkCreateResult,
    );
  }

  @override
  List<Object?> get props => [
    status,
    transactions,
    errorMessage,
    hasReachedMax,
    nextCursor,
    currentMonth,
    currentYear,
    yearStatus,
    yearTransactions,
    currentAssetFilter,
    currentCategoryFilter,
    currentStartDateFilter,
    currentEndDateFilter,
    currentSearchQuery,
    currentSortBy,
    currentSortOrder,
    currentMinAmount,
    currentMaxAmount,
    writeStatus,
    writeAction,
    writeSuccessMessage,
    writeErrorMessage,
    lastCreatedTransaction,
    bulkCreateResult,
  ];
}
