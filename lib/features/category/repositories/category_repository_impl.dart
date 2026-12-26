import 'package:ikuyo_finance/core/wrapper/user_exception.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:fpdart/fpdart.dart' hide Order;
import 'package:ikuyo_finance/core/storage/query_extensions.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/core/service/app_file_storage.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';
import 'package:ikuyo_finance/core/wrapper/failure.dart';
import 'package:ikuyo_finance/core/wrapper/success.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/category/models/create_category_params.dart';
import 'package:ikuyo_finance/features/category/models/get_categories_params.dart';
import 'package:ikuyo_finance/features/category/models/update_category_params.dart';
import 'package:ikuyo_finance/features/category/repositories/category_repository.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

// * Subfolder for category icons in app storage
const _kCategoryIconsFolder = 'category_icons';

class CategoryRepositoryImpl implements CategoryRepository {
  final ObjectBoxStorage _storage;
  final AppFileStorage _fileStorage;

  const CategoryRepositoryImpl(this._storage, this._fileStorage);

  Box<Category> get _box => _storage.box<Category>();

  Category? _findCategory(String ulid) => _box
      .query(Category_.ulid.equals(ulid).and(Category_.deletedAt.isNull()))
      .findFirstAndClose();

  int _countChildren(int categoryId) => _box
      .query(
        Category_.parent.equals(categoryId).and(Category_.deletedAt.isNull()),
      )
      .countAndClose();

  @override
  TaskEither<Failure, Success<Category>> createCategory(
    CreateCategoryParams params,
  ) {
    return TaskEither.tryCatch(
      () async {
        logService('Buat kategori');

        // * Save icon to app storage
        final savedIconPath = await _fileStorage.saveFile(
          params.icon,
          subFolder: _kCategoryIconsFolder,
        );

        final category = Category(
          name: params.name,
          type: params.type.index,
          icon: savedIconPath,
          color: params.color,
        );

        // * Set parent jika ada
        if (params.parentUlid != null) {
          final parent = _findCategory(params.parentUlid!);

          if (parent == null) {
            throw UserException(LocaleKeys.categoryMessageParentNotFound.tr());
          }

          // * Validate: parent must not have a parent (only 1 level nesting)
          // * Parent boleh punya banyak children, tapi children tidak boleh punya children lagi
          if (parent.parent.target != null) {
            throw UserException(LocaleKeys.categoryMessageNestedSub.tr());
          }

          if (parent.type != category.type) {
            throw UserException(LocaleKeys.categoryMessageTypeMismatch.tr());
          }

          category.parent.target = parent;
        }

        _box.put(category);
        logInfo('Kategori berhasil dibuat');

        return Success(
          message: LocaleKeys.categoryMessageCreated.tr(),
          data: category,
        );
      },
      (error, stackTrace) {
        logError('Gagal membuat kategori', error, stackTrace);
        return Failure(
          message: error is UserException
              ? error.message
              : LocaleKeys.categoryMessageCreateFailed.tr(),
        );
      },
    );
  }

  @override
  TaskEither<Failure, SuccessCursor<Category>> getCategories(
    GetCategoriesParams params,
  ) {
    return TaskEither.tryCatch(
      () async {
        logService(
          'Ambil kategori',
          'cursor: ${params.cursor}, limit: ${params.limit}, urutkan: ${params.sortBy}',
        );

        // * Build conditions list
        final List<Condition<Category>> conditions = [
          Category_.deletedAt.isNull(),
        ];

        // * Filter by type
        if (params.type != null) {
          conditions.add(Category_.type.equals(params.type!.index));
        }

        // * Case-insensitive search by name
        if (params.searchQuery != null && params.searchQuery!.isNotEmpty) {
          conditions.add(
            Category_.name.contains(params.searchQuery!, caseSensitive: false),
          );
        }

        // * Filter parent & root di dalam query lewat id relasi (P03)
        if (params.parentUlid != null) {
          final parentId = _box
              .query(
                Category_.ulid
                    .equals(params.parentUlid!)
                    .and(Category_.deletedAt.isNull()),
              )
              .findIdsAndClose()
              .firstOrNull;
          // * Parent tidak ada: id -1 tidak cocok dengan relasi mana pun
          conditions.add(Category_.parent.equals(parentId ?? -1));
        }
        if (params.isRootOnly == true) {
          conditions.add(
            Category_.parent.equals(0).or(Category_.parent.isNull()),
          );
        }

        // * Build query with conditions
        Condition<Category> combinedCondition = conditions.first;
        for (int i = 1; i < conditions.length; i++) {
          combinedCondition = combinedCondition.and(conditions[i]);
        }
        final queryBuilder = _box.query(combinedCondition);

        // * Apply sorting based on sortBy parameter
        final orderFlags = params.sortOrder == CategorySortOrder.descending
            ? Order.descending
            : 0;

        switch (params.sortBy) {
          case CategorySortBy.name:
            queryBuilder.order(Category_.name, flags: orderFlags);
            break;
          case CategorySortBy.createdAt:
            queryBuilder.order(Category_.createdAt, flags: orderFlags);
            break;
        }

        // * Halaman langsung dari query + 1 baris look-ahead (P03)
        final offset = params.cursor != null
            ? int.tryParse(params.cursor!) ?? 0
            : 0;
        final results = queryBuilder.findPageAndClose(
          offset: offset,
          limit: params.limit + 1,
        );

        final hasMore = results.length > params.limit;
        final categories = hasMore ? results.sublist(0, params.limit) : results;

        final cursorInfo = CursorInfo(
          nextCursor: hasMore ? (offset + params.limit).toString() : '',
          hasNextPage: hasMore,
          perPage: params.limit,
        );

        logInfo('Kategori diambil: ${categories.length}, adaLagi: $hasMore');

        return SuccessCursor(
          message: 'Kategori berhasil diambil',
          data: categories,
          cursor: cursorInfo,
        );
      },
      (error, stackTrace) {
        logError('Gagal mengambil kategori', error, stackTrace);
        return Failure(message: LocaleKeys.categoryMessageLoadFailed.tr());
      },
    );
  }

  @override
  TaskEither<Failure, Success<Category>> getCategoryById({
    required String ulid,
  }) {
    return TaskEither.tryCatch(
      () async {
        logService('Ambil kategori berdasarkan id', ulid);

        final category = _findCategory(ulid);

        if (category == null) {
          throw UserException(LocaleKeys.categoryMessageNotFound.tr());
        }

        logInfo('Kategori berhasil diambil');
        return Success(message: 'Kategori berhasil diambil', data: category);
      },
      (error, stackTrace) {
        logError('Gagal mengambil kategori berdasarkan id', error, stackTrace);
        return Failure(
          message: error is UserException
              ? error.message
              : LocaleKeys.categoryMessageLoadFailed.tr(),
        );
      },
    );
  }

  @override
  TaskEither<Failure, Success<Category>> updateCategory(
    UpdateCategoryParams params,
  ) {
    return TaskEither.tryCatch(
      () async {
        logService('Perbarui kategori', params.ulid);

        final category = _findCategory(params.ulid);

        if (category == null) {
          throw UserException(LocaleKeys.categoryMessageNotFound.tr());
        }

        // ! Tipe kategori yang sudah dipakai transaksi tidak boleh diubah,
        // ! karena arah saldo transaksi lama bergantung padanya. Anggaran hanya
        // ! untuk pengeluaran; arah sebaliknya dibiarkan agar bisa diperbaiki
        if (params.type != null &&
            params.type!.index != category.type &&
            (_countTransactionsUsing(category.id) > 0 ||
                _countAutoItemsUsing(category.id) > 0 ||
                params.type == CategoryType.income &&
                    _countBudgetsUsing(category.id) > 0)) {
          throw UserException(
            LocaleKeys.categoryUpsertInUseTypeChangeBlocked.tr(),
          );
        }

        // * Hierarki satu tipe: induk dan anak harus bertipe sama
        final targetType = params.type?.index ?? category.type;
        if (targetType != category.type) {
          final keepsParent =
              params.parentUlid == null &&
              !params.clearParent &&
              category.parent.target != null;
          final hasChildren = _countChildren(category.id);
          if (keepsParent || hasChildren > 0) {
            throw UserException(LocaleKeys.categoryMessageTypeMismatch.tr());
          }
        }

        // * Update fields jika ada
        if (params.name != null) category.name = params.name!;
        if (params.type != null) category.type = params.type!.index;
        if (params.color != null) category.color = params.color;

        // * Handle icon update - save new and delete old
        if (params.icon != null && params.icon != category.icon) {
          final savedIconPath = await _fileStorage.updateFile(
            newPath: params.icon,
            oldPath: category.icon,
            subFolder: _kCategoryIconsFolder,
          );
          category.icon = savedIconPath;
        }

        // * Update parent jika ada perubahan
        if (params.parentUlid != null) {
          if (params.parentUlid == params.ulid) {
            throw UserException(LocaleKeys.categoryMessageSelfParent.tr());
          }

          final parent = _findCategory(params.parentUlid!);

          if (parent == null) {
            throw UserException(LocaleKeys.categoryMessageParentNotFound.tr());
          }

          // * Validate: parent must not have a parent (only 1 level nesting)
          if (parent.parent.target != null) {
            throw UserException(LocaleKeys.categoryMessageNestedSub.tr());
          }

          // * Validate: category being edited must not have children
          final childCount = _countChildren(category.id);
          if (childCount > 0) {
            throw UserException(
              LocaleKeys.categoryMessageHasChildrenCannotNest.tr(),
            );
          }

          if (parent.type != targetType) {
            throw UserException(LocaleKeys.categoryMessageTypeMismatch.tr());
          }

          category.parent.target = parent;
        } else if (params.clearParent) {
          // * Promote to root
          category.parent.target = null;
        }

        category.updatedAt = DateTime.now();
        _box.put(category);

        logInfo('Kategori berhasil diperbarui');
        return Success(
          message: LocaleKeys.categoryMessageUpdated.tr(),
          data: category,
        );
      },
      (error, stackTrace) {
        logError('Gagal memperbarui kategori', error, stackTrace);
        return Failure(
          message: error is UserException
              ? error.message
              : LocaleKeys.categoryMessageUpdateFailed.tr(),
        );
      },
    );
  }

  @override
  TaskEither<Failure, ActionSuccess> deleteCategory({required String ulid}) {
    return TaskEither.tryCatch(
      () async {
        logService('Hapus kategori', ulid);

        final category = _findCategory(ulid);

        if (category == null) {
          throw UserException(LocaleKeys.categoryMessageNotFound.tr());
        }

        // * Check jika ada child categories
        final childCount = _countChildren(category.id);

        if (childCount > 0) {
          throw UserException(
            LocaleKeys.categoryMessageHasChildrenCannotDelete.tr(),
          );
        }

        // ! Blokir hapus jika masih dipakai transaksi / anggaran (tanpa cascade)
        final transactionCount = _countTransactionsUsing(category.id);
        final budgetCount = _countBudgetsUsing(category.id);
        if (transactionCount > 0 || budgetCount > 0) {
          throw UserException(
            LocaleKeys.categoryUpsertInUseDeleteBlocked.tr(
              namedArgs: {
                'transactions': '$transactionCount',
                'budgets': '$budgetCount',
              },
            ),
          );
        }

        final itemCount = _countAutoItemsUsing(category.id);
        if (itemCount > 0) {
          throw UserException(
            LocaleKeys.categoryUpsertInUseByAutoBlocked.tr(
              namedArgs: {'count': '$itemCount'},
            ),
          );
        }

        // * Delete icon file from app storage
        await _fileStorage.deleteFile(category.icon);

        category.icon = null;
        category.deletedAt = category.updatedAt = DateTime.now();
        _box.put(category);
        logInfo('Kategori berhasil dihapus');

        return ActionSuccess(message: LocaleKeys.categoryMessageDeleted.tr());
      },
      (error, stackTrace) {
        logError('Gagal menghapus kategori', error, stackTrace);
        return Failure(
          message: error is UserException
              ? error.message
              : LocaleKeys.categoryMessageDeleteFailed.tr(),
        );
      },
    );
  }

  @override
  TaskEither<Failure, Success<List<Category>>> getValidParentCategories({
    required CategoryType type,
    String? excludeUlid,
  }) {
    return TaskEither.tryCatch(
      () async {
        logService(
          'Ambil kategori induk yang valid',
          'tipe: ${type.name}, kecualiUlid: $excludeUlid',
        );

        // * Get all categories with the same type
        final allCategories = _box
            .query(
              Category_.type
                  .equals(type.index)
                  .and(Category_.deletedAt.isNull()),
            )
            .findAndClose();

        // * Filter valid parents:
        // * 1. Must be root (no parent) - children tidak boleh punya children lagi
        // * 2. Must not be the category being edited
        // * Parent boleh punya banyak children, jadi tidak perlu cek hasNoChildren
        final validParents = allCategories.where((cat) {
          final isRoot = cat.parent.target == null;
          final isNotSelf = excludeUlid == null || cat.ulid != excludeUlid;
          return isRoot && isNotSelf;
        }).toList();

        logInfo('Kategori induk yang valid: ${validParents.length}');
        return Success(
          message: 'Kategori induk yang valid berhasil diambil',
          data: validParents,
        );
      },
      (error, stackTrace) {
        logError(
          'Gagal mengambil kategori induk yang valid',
          error,
          stackTrace,
        );
        return Failure(message: LocaleKeys.categoryMessageParentsFailed.tr());
      },
    );
  }

  @override
  TaskEither<Failure, Success<bool>> hasChildren({required String ulid}) {
    return TaskEither.tryCatch(
      () async {
        logService('Cek kategori memiliki anak', ulid);

        // * Cek keberadaan anak via relasi parent (tanpa memuat semua, NEW-5)
        final hasChildren =
            (_box.query(Category_.deletedAt.isNull())
                  ..link(Category_.parent, Category_.ulid.equals(ulid)))
                .countAndClose() >
            0;

        logInfo('Kategori memiliki anak: $hasChildren');
        return Success(message: 'Pengecekan selesai', data: hasChildren);
      },
      (error, stackTrace) {
        logError('Gagal mengecek anak kategori', error, stackTrace);
        return Failure(
          message: LocaleKeys.categoryMessageChildCheckFailed.tr(),
        );
      },
    );
  }

  int _countTransactionsUsing(int categoryId) {
    final query = _storage
        .box<Transaction>()
        .query(
          Transaction_.category
              .equals(categoryId)
              .and(Transaction_.deletedAt.isNull()),
        )
        .build();
    final count = query.count();
    query.close();
    return count;
  }

  int _countAutoItemsUsing(int categoryId) => _storage
      .box<AutoTransactionItem>()
      .query(
        AutoTransactionItem_.category
            .equals(categoryId)
            .and(AutoTransactionItem_.deletedAt.isNull()),
      )
      .countAndClose();

  int _countBudgetsUsing(int categoryId) {
    final query = _storage
        .box<Budget>()
        .query(
          Budget_.category.equals(categoryId).and(Budget_.deletedAt.isNull()),
        )
        .build();
    final count = query.count();
    query.close();
    return count;
  }
}
