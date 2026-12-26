part of 'category_bloc.dart';

// * Status untuk read operations (fetch, load more)
enum CategoryStatus { initial, loading, loadingMore, success, failure }

// * Status untuk write operations (create, update, delete)
enum CategoryWriteStatus { initial, loading, success, failure }

// * Action type for write operations
enum CategoryWriteAction { none, create, update, delete, batchDelete }

final class CategoryState extends Equatable {
  // * Read state
  final CategoryStatus status;
  final List<Category> categories;
  final String? errorMessage;
  final bool hasReachedMax;
  final String? nextCursor;

  // * Filter state
  final CategoryType? currentTypeFilter;
  final String? currentSearchQuery;
  final CategorySortBy currentSortBy;
  final CategorySortOrder currentSortOrder;
  final String? currentParentUlidFilter;
  final bool? currentIsRootOnlyFilter;

  // * Write state (terpisah dari read)
  final CategoryWriteStatus writeStatus;
  final CategoryWriteAction writeAction;
  final String? writeSuccessMessage;
  final String? writeErrorMessage;
  final Category? lastCreatedCategory;

  // * Valid parent categories for nesting
  final List<Category> validParentCategories;
  final bool isLoadingParentCategories;

  // * Check if editing category has children
  final bool? editingCategoryHasChildren;

  // * Tab jenis yang terakhir dimuat; sheet filter tidak mengubahnya
  final CategoryType? currentTabType;

  const CategoryState({
    this.status = CategoryStatus.initial,
    this.categories = const [],
    this.errorMessage,
    this.hasReachedMax = false,
    this.nextCursor,
    this.currentTypeFilter,
    this.currentSearchQuery,
    this.currentSortBy = CategorySortBy.createdAt,
    this.currentSortOrder = CategorySortOrder.descending,
    this.currentParentUlidFilter,
    this.currentIsRootOnlyFilter,
    this.writeStatus = CategoryWriteStatus.initial,
    this.writeAction = CategoryWriteAction.none,
    this.writeSuccessMessage,
    this.writeErrorMessage,
    this.lastCreatedCategory,
    this.validParentCategories = const [],
    this.isLoadingParentCategories = false,
    this.editingCategoryHasChildren,
    this.currentTabType,
  });

  // * Factory constructors for cleaner state creation
  const CategoryState.initial() : this();

  // * Computed properties
  bool get isLoading => status == CategoryStatus.loading;
  bool get isLoadingMore => status == CategoryStatus.loadingMore;
  bool get isWriting => writeStatus == CategoryWriteStatus.loading;

  // * Ada filter atau urutan yang berbeda dari bawaan; jenis milik tab
  // * bukan filter
  bool get hasActiveFilters =>
      currentTypeFilter != currentTabType ||
      currentSearchQuery != null ||
      currentParentUlidFilter != null ||
      currentIsRootOnlyFilter != null ||
      currentSortBy != CategorySortBy.createdAt ||
      currentSortOrder != CategorySortOrder.descending;

  // * Get current params for refetching (useful for pagination)
  GetCategoriesParams get currentParams => GetCategoriesParams(
    cursor: nextCursor,
    type: currentTypeFilter,
    searchQuery: currentSearchQuery,
    sortBy: currentSortBy,
    sortOrder: currentSortOrder,
    parentUlid: currentParentUlidFilter,
    isRootOnly: currentIsRootOnlyFilter,
  );

  CategoryState copyWith({
    CategoryStatus? status,
    List<Category>? categories,
    String? Function()? errorMessage,
    bool? hasReachedMax,
    String? Function()? nextCursor,
    CategoryType? Function()? currentTypeFilter,
    String? Function()? currentSearchQuery,
    CategorySortBy? currentSortBy,
    CategorySortOrder? currentSortOrder,
    String? Function()? currentParentUlidFilter,
    bool? Function()? currentIsRootOnlyFilter,
    CategoryWriteStatus? writeStatus,
    CategoryWriteAction? writeAction,
    String? Function()? writeSuccessMessage,
    String? Function()? writeErrorMessage,
    Category? Function()? lastCreatedCategory,
    List<Category>? validParentCategories,
    bool? isLoadingParentCategories,
    bool? Function()? editingCategoryHasChildren,
    CategoryType? Function()? currentTabType,
  }) {
    return CategoryState(
      status: status ?? this.status,
      categories: categories ?? this.categories,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      nextCursor: nextCursor != null ? nextCursor() : this.nextCursor,
      currentTypeFilter: currentTypeFilter != null
          ? currentTypeFilter()
          : this.currentTypeFilter,
      currentSearchQuery: currentSearchQuery != null
          ? currentSearchQuery()
          : this.currentSearchQuery,
      currentSortBy: currentSortBy ?? this.currentSortBy,
      currentSortOrder: currentSortOrder ?? this.currentSortOrder,
      currentParentUlidFilter: currentParentUlidFilter != null
          ? currentParentUlidFilter()
          : this.currentParentUlidFilter,
      currentIsRootOnlyFilter: currentIsRootOnlyFilter != null
          ? currentIsRootOnlyFilter()
          : this.currentIsRootOnlyFilter,
      writeStatus: writeStatus ?? this.writeStatus,
      writeAction: writeAction ?? this.writeAction,
      writeSuccessMessage: writeSuccessMessage != null
          ? writeSuccessMessage()
          : this.writeSuccessMessage,
      writeErrorMessage: writeErrorMessage != null
          ? writeErrorMessage()
          : this.writeErrorMessage,
      lastCreatedCategory: lastCreatedCategory != null
          ? lastCreatedCategory()
          : this.lastCreatedCategory,
      validParentCategories:
          validParentCategories ?? this.validParentCategories,
      isLoadingParentCategories:
          isLoadingParentCategories ?? this.isLoadingParentCategories,
      editingCategoryHasChildren: editingCategoryHasChildren != null
          ? editingCategoryHasChildren()
          : this.editingCategoryHasChildren,
      currentTabType: currentTabType != null
          ? currentTabType()
          : this.currentTabType,
    );
  }

  @override
  List<Object?> get props => [
    status,
    categories,
    errorMessage,
    hasReachedMax,
    nextCursor,
    currentTypeFilter,
    currentSearchQuery,
    currentSortBy,
    currentSortOrder,
    currentParentUlidFilter,
    currentIsRootOnlyFilter,
    writeStatus,
    writeAction,
    writeSuccessMessage,
    writeErrorMessage,
    lastCreatedCategory,
    validParentCategories,
    isLoadingParentCategories,
    editingCategoryHasChildren,
    currentTabType,
  ];
}
