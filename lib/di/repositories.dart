import 'package:ikuyo_finance/core/currency/service/exchange_rate_service.dart';
import 'package:ikuyo_finance/core/currency/utils/money.dart';
import 'package:ikuyo_finance/core/service/app_file_storage.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/di/service_locator.dart';
import 'package:ikuyo_finance/features/auth/repositories/auth_repository.dart';
import 'package:ikuyo_finance/features/auth/repositories/auth_repository_impl.dart';
import 'package:ikuyo_finance/features/auto_transaction/repositories/auto_transaction_repository.dart';
import 'package:ikuyo_finance/features/auto_transaction/repositories/auto_transaction_repository_impl.dart';
import 'package:ikuyo_finance/features/backup/repositories/backup_repository.dart';
import 'package:ikuyo_finance/features/backup/repositories/backup_repository_impl.dart';
import 'package:ikuyo_finance/features/budget/repositories/budget_repository.dart';
import 'package:ikuyo_finance/features/budget/repositories/budget_repository_impl.dart';
import 'package:ikuyo_finance/features/category/repositories/category_repository.dart';
import 'package:ikuyo_finance/features/category/repositories/category_repository_impl.dart';
import 'package:ikuyo_finance/features/transaction/repositories/transaction_repository.dart';
import 'package:ikuyo_finance/features/transaction/repositories/transaction_repository_impl.dart';
import 'package:ikuyo_finance/features/asset/repositories/asset_repository.dart';
import 'package:ikuyo_finance/features/asset/repositories/asset_repository_impl.dart';
import 'package:ikuyo_finance/features/export/repositories/export_repository.dart';
import 'package:ikuyo_finance/features/export/repositories/export_repository_impl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void setupRepositories() {
  getIt
    ..registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(
        getIt.isRegistered<SupabaseClient>() ? getIt<SupabaseClient>() : null,
      ),
    )
    ..registerLazySingleton<CategoryRepository>(
      () => CategoryRepositoryImpl(
        getIt<ObjectBoxStorage>(),
        getIt<AppFileStorage>(),
      ),
    )
    ..registerLazySingleton<AssetRepository>(
      () => AssetRepositoryImpl(
        getIt<ObjectBoxStorage>(),
        getIt<AppFileStorage>(),
        _rates,
      ),
    )
    ..registerLazySingleton<BudgetRepository>(
      () => BudgetRepositoryImpl(getIt<ObjectBoxStorage>(), _rates),
    )
    ..registerLazySingleton<TransactionRepository>(
      () => TransactionRepositoryImpl(getIt<ObjectBoxStorage>(), _rates),
    )
    ..registerLazySingleton<BackupRepository>(
      () => BackupRepositoryImpl(getIt<ObjectBoxStorage>()),
    )
    ..registerLazySingleton<AutoTransactionRepository>(
      () => AutoTransactionRepositoryImpl(getIt<ObjectBoxStorage>()),
    )
    ..registerLazySingleton<ExportRepository>(
      () => ExportRepositoryImpl(getIt<ObjectBoxStorage>()),
    );
}

/// Kurs terakhir yang berhasil diambil
ExchangeRates? _rates() => getIt<ExchangeRateService>().cached();
