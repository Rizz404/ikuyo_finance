import 'package:easy_localization/easy_localization.dart';
import 'package:fpdart/fpdart.dart' hide Order;
import 'package:ikuyo_finance/core/storage/query_extensions.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/core/service/app_file_storage.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_book.dart';
import 'package:ikuyo_finance/core/currency/utils/money.dart';
import 'package:ikuyo_finance/features/asset/services/asset_history.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';
import 'package:ikuyo_finance/core/wrapper/failure.dart';
import 'package:ikuyo_finance/core/wrapper/success.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/asset/models/create_asset_params.dart';
import 'package:ikuyo_finance/features/asset/models/get_assets_params.dart';
import 'package:ikuyo_finance/features/asset/models/update_asset_params.dart';
import 'package:ikuyo_finance/features/asset/repositories/asset_repository.dart';
import 'package:ikuyo_finance/features/asset/services/asset_balance.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

const _currencyLockedMessage =
    'Mata uang aset yang pernah punya transaksi atau item otomatis tidak bisa diganti';
const _newBalanceMessage = 'Isi saldo dalam mata uang yang baru';

// * Subfolder for asset icons in app storage
const _kAssetIconsFolder = 'asset_icons';

class AssetRepositoryImpl implements AssetRepository {
  final ObjectBoxStorage _storage;
  final AppFileStorage _fileStorage;

  final RateReader? _rates;

  const AssetRepositoryImpl(this._storage, this._fileStorage, [this._rates]);

  Box<Asset> get _box => _storage.box<Asset>();

  Asset? _findAsset(String ulid) => _box
      .query(Asset_.ulid.equals(ulid).and(Asset_.deletedAt.isNull()))
      .findFirstAndClose();

  CurrencyBook get _book => CurrencyBook.read(_storage.store);

  @override
  bool isCurrencyLocked(Asset asset) =>
      assetHasHistory(_storage.store, asset.id);

  @override
  TaskEither<Failure, Success<Asset>> createAsset(CreateAssetParams params) {
    return TaskEither.tryCatch(
      () async {
        logService('Buat aset');

        // * Save icon to app storage
        final savedIconPath = await _fileStorage.saveFile(
          params.icon,
          subFolder: _kAssetIconsFolder,
        );

        // * Aset baru belum punya transaksi: saldo awal = saldo
        final currency = params.currency ?? _book.main;
        final asset = Asset(
          name: params.name,
          type: params.type.index,
          openingBalanceMinor: amountToMinor(
            params.balance,
            CurrencyBook.digits(currency),
          ),
          currency: currency.name,
          icon: savedIconPath,
        );

        _box.put(asset);
        asset.balanceMinor = asset.openingBalanceMinor;
        logInfo('Aset berhasil dibuat');

        return Success(message: 'Aset berhasil dibuat', data: asset);
      },
      (error, stackTrace) {
        logError('Gagal membuat aset', error, stackTrace);
        return Failure(message: 'Gagal membuat aset. Silakan coba lagi.');
      },
    );
  }

  @override
  TaskEither<Failure, SuccessCursor<Asset>> getAssets(GetAssetsParams params) {
    return TaskEither.tryCatch(
      () async {
        logService(
          'Ambil aset',
          'cursor: ${params.cursor}, limit: ${params.limit}, urutkan: ${params.sortBy}',
        );

        // * Build conditions list
        final List<Condition<Asset>> conditions = [Asset_.deletedAt.isNull()];

        // * Filter by type
        if (params.type != null) {
          conditions.add(Asset_.type.equals(params.type!.index));
        }

        // * Case-insensitive search by name
        if (params.searchQuery != null && params.searchQuery!.isNotEmpty) {
          conditions.add(
            Asset_.name.contains(params.searchQuery!, caseSensitive: false),
          );
        }

        // * Build query with conditions
        Condition<Asset> combinedCondition = conditions.first;
        for (int i = 1; i < conditions.length; i++) {
          combinedCondition = combinedCondition.and(conditions[i]);
        }
        final queryBuilder = _box.query(combinedCondition);

        final descending = params.sortOrder == AssetSortOrder.descending;
        final orderFlags = descending ? Order.descending : 0;
        final offset = params.cursor != null
            ? int.tryParse(params.cursor!) ?? 0
            : 0;

        // * Saldo dihitung, bukan kolom: urut dan filter menurut saldo
        // * memuat semua aset yang cocok, lalu dipotong per halaman
        final byBalance =
            params.sortBy == AssetSortBy.balance ||
            params.minBalance != null ||
            params.maxBalance != null;
        switch (params.sortBy) {
          case AssetSortBy.name:
            queryBuilder.order(Asset_.name, flags: orderFlags);
            break;
          case AssetSortBy.createdAt:
            queryBuilder.order(Asset_.createdAt, flags: orderFlags);
            break;
          case AssetSortBy.balance:
            break;
        }

        // * Halaman + 1 baris look-ahead untuk hasNextPage (P03)
        final List<Asset> results;
        if (byBalance) {
          final all = queryBuilder.findAndClose();
          fillBalances(_storage.store, all);
          final book = _book;
          final min = params.minBalance, max = params.maxBalance;
          final sorted = params.sortBy == AssetSortBy.balance;
          final List<Asset> arranged;
          if (all.every((a) => book.of(a) == book.main)) {
            final digits = CurrencyBook.digits(book.main);
            if (min != null) {
              final limit = amountToMinor(min, digits);
              all.removeWhere((a) => a.balanceMinor! < limit);
            }
            if (max != null) {
              final limit = amountToMinor(max, digits);
              all.removeWhere((a) => a.balanceMinor! > limit);
            }
            if (sorted) {
              all.sort((a, b) {
                final order = a.balanceMinor!.compareTo(b.balanceMinor!);
                if (order == 0) return a.id.compareTo(b.id);
                return descending ? -order : order;
              });
            }
            arranged = all;
          } else {
            arranged = arrangeByAmount(
              all,
              currencyOf: book.of,
              minorOf: (a) => a.balanceMinor!,
              main: book.main,
              rates: _rates?.call(),
              min: min,
              max: max,
              descending: sorted ? descending : null,
              tieBreak: (a, b) => a.id.compareTo(b.id),
            );
          }
          results = arranged.skip(offset).take(params.limit + 1).toList();
        } else {
          results = queryBuilder.findPageAndClose(
            offset: offset,
            limit: params.limit + 1,
          );
          fillBalances(_storage.store, results);
        }

        final hasMore = results.length > params.limit;
        final assets = hasMore ? results.sublist(0, params.limit) : results;

        final cursorInfo = CursorInfo(
          nextCursor: hasMore ? (offset + params.limit).toString() : '',
          hasNextPage: hasMore,
          perPage: params.limit,
        );

        logInfo('Aset diambil: ${assets.length}, adaLagi: $hasMore');

        return SuccessCursor(
          message: 'Aset berhasil diambil',
          data: assets,
          cursor: cursorInfo,
        );
      },
      (error, stackTrace) {
        logError('Gagal mengambil aset', error, stackTrace);
        return Failure(message: 'Gagal mengambil aset. Silakan coba lagi.');
      },
    );
  }

  @override
  TaskEither<Failure, Success<Asset>> getAssetById({required String ulid}) {
    return TaskEither.tryCatch(
      () async {
        logService('Ambil aset berdasarkan id', ulid);

        final asset = _findAsset(ulid);

        if (asset == null) {
          throw Exception('Aset tidak ditemukan');
        }

        fillBalances(_storage.store, [asset]);
        logInfo('Aset berhasil diambil');
        return Success(message: 'Aset berhasil diambil', data: asset);
      },
      (error, stackTrace) {
        logError('Gagal mengambil aset berdasarkan id', error, stackTrace);
        return Failure(
          message: error.toString().contains('tidak ditemukan')
              ? 'Aset tidak ditemukan'
              : 'Gagal mengambil aset. Silakan coba lagi.',
        );
      },
    );
  }

  @override
  TaskEither<Failure, Success<Asset>> updateAsset(UpdateAssetParams params) {
    return TaskEither.tryCatch(
      () async {
        logService('Perbarui aset', params.ulid);

        final asset = _findAsset(params.ulid);

        if (asset == null) {
          throw Exception('Aset tidak ditemukan');
        }

        final current = _book.of(asset);
        final currency = params.currency ?? current;
        if (currency != current) {
          if (assetHasHistory(_storage.store, asset.id)) {
            throw Exception(_currencyLockedMessage);
          }
          // * Saldo lama tidak boleh berganti arti diam-diam
          if (params.balance == null && asset.openingBalanceMinor != 0) {
            throw Exception(_newBalanceMessage);
          }
        }

        // * Update fields jika ada
        if (params.name != null) asset.name = params.name!;
        if (params.type != null) asset.type = params.type!.index;

        // * Handle icon update - save new and delete old
        if (params.icon != null && params.icon != asset.icon) {
          final savedIconPath = await _fileStorage.updateFile(
            newPath: params.icon,
            oldPath: asset.icon,
            subFolder: _kAssetIconsFolder,
          );
          asset.icon = savedIconPath;
        }

        // * Edit saldo menyesuaikan saldo awal, tanpa transaksi koreksi
        _storage.store.runInTransaction(TxMode.write, () {
          asset.currency = currency.name;
          if (params.balance != null) {
            asset.openingBalanceMinor =
                amountToMinor(params.balance!, CurrencyBook.digits(currency)) -
                assetEffectMinor(_storage.store, asset.id);
          }
          asset.updatedAt = DateTime.now();
          _box.put(asset);
          fillBalances(_storage.store, [asset]);
        });

        logInfo('Aset berhasil diperbarui');
        return Success(message: 'Aset berhasil diperbarui', data: asset);
      },
      (error, stackTrace) {
        logError('Gagal memperbarui aset', error, stackTrace);
        return Failure(
          message: error.toString().contains('tidak ditemukan')
              ? 'Aset tidak ditemukan'
              : error.toString().contains(_currencyLockedMessage)
              ? _currencyLockedMessage
              : error.toString().contains(_newBalanceMessage)
              ? _newBalanceMessage
              : 'Gagal memperbarui aset. Silakan coba lagi.',
        );
      },
    );
  }

  @override
  TaskEither<Failure, ActionSuccess> deleteAsset({required String ulid}) {
    return TaskEither.tryCatch(
      () async {
        logService('Hapus aset', ulid);

        final asset = _findAsset(ulid);

        if (asset == null) {
          throw Exception('Aset tidak ditemukan');
        }

        // ! Blokir hapus jika masih dipakai transaksi (tanpa cascade)
        final usageQuery = _storage
            .box<Transaction>()
            .query(
              Transaction_.asset
                  .equals(asset.id)
                  .and(Transaction_.deletedAt.isNull()),
            )
            .build();
        final transactionCount = usageQuery.count();
        usageQuery.close();
        if (transactionCount > 0) {
          throw _AssetInUseException(
            LocaleKeys.assetUpsertInUseDeleteBlocked.tr(
              namedArgs: {'count': '$transactionCount'},
            ),
          );
        }

        final itemCount = _storage
            .box<AutoTransactionItem>()
            .query(
              AutoTransactionItem_.asset
                  .equals(asset.id)
                  .and(AutoTransactionItem_.deletedAt.isNull()),
            )
            .countAndClose();
        if (itemCount > 0) {
          throw _AssetInUseException(
            LocaleKeys.assetUpsertInUseByAutoBlocked.tr(
              namedArgs: {'count': '$itemCount'},
            ),
          );
        }

        // * Delete icon file from app storage
        await _fileStorage.deleteFile(asset.icon);

        asset.icon = null;
        asset.deletedAt = asset.updatedAt = DateTime.now();
        _box.put(asset);
        logInfo('Aset berhasil dihapus');

        return const ActionSuccess(message: 'Aset berhasil dihapus');
      },
      (error, stackTrace) {
        logError('Gagal menghapus aset', error, stackTrace);
        if (error is _AssetInUseException) {
          return Failure(message: error.message);
        }
        return Failure(
          message: error.toString().contains('tidak ditemukan')
              ? 'Aset tidak ditemukan'
              : 'Gagal menghapus aset. Silakan coba lagi.',
        );
      },
    );
  }
}

// * Error khusus: aset masih dipakai transaksi
class _AssetInUseException implements Exception {
  final String message;
  const _AssetInUseException(this.message);

  @override
  String toString() => message;
}
