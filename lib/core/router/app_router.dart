import 'package:go_router/go_router.dart';
import 'package:ikuyo_finance/core/router/app_page_transitions.dart';
import 'package:ikuyo_finance/core/router/app_routes.dart';
import 'package:ikuyo_finance/core/router/router_listenables.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/asset/screens/asset_screen.dart';
import 'package:ikuyo_finance/features/asset/screens/asset_search_screen.dart';
import 'package:ikuyo_finance/features/asset/screens/asset_upsert_screen.dart';
import 'package:ikuyo_finance/features/auth/screens/sign_in_screen.dart';
import 'package:ikuyo_finance/features/auth/screens/sign_up_screen.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/screens/auto_transaction_group_upsert_screen.dart';
import 'package:ikuyo_finance/features/auto_transaction/screens/auto_transaction_item_list_screen.dart';
import 'package:ikuyo_finance/features/auto_transaction/screens/auto_transaction_item_upsert_screen.dart';
import 'package:ikuyo_finance/features/auto_transaction/screens/auto_transaction_log_screen.dart';
import 'package:ikuyo_finance/features/auto_transaction/screens/auto_transaction_screen.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/budget/screens/budget_screen.dart';
import 'package:ikuyo_finance/features/budget/screens/budget_search_screen.dart';
import 'package:ikuyo_finance/features/budget/screens/budget_upsert_screen.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/category/screens/category_screen.dart';
import 'package:ikuyo_finance/features/category/screens/category_search_screen.dart';
import 'package:ikuyo_finance/features/category/screens/category_upsert_screen.dart';
import 'package:ikuyo_finance/features/other/screens/other_screen.dart';
import 'package:ikuyo_finance/features/other/screens/setting_screen.dart';
import 'package:ikuyo_finance/features/backup/screens/backup_screen.dart';
import 'package:ikuyo_finance/features/data_check/screens/data_check_screen.dart';
import 'package:ikuyo_finance/features/data_check/screens/orphan_transactions_screen.dart';
import 'package:ikuyo_finance/di/service_locator.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_scheduler.dart';
import 'package:ikuyo_finance/features/data_migration/screens/database_copies_screen.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_restore.dart';
import 'package:ikuyo_finance/features/data_migration/screens/missed_schedules_screen.dart';
import 'package:ikuyo_finance/features/export/screens/export_screen.dart';
import 'package:ikuyo_finance/features/security/screens/security_settings_screen.dart';
import 'package:ikuyo_finance/features/statistic/screens/statistic_screen.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/screens/transaction_bulk_copy_screen.dart';
import 'package:ikuyo_finance/features/transaction/screens/transaction_screen.dart';
import 'package:ikuyo_finance/features/transaction/screens/transaction_search_screen.dart';
import 'package:ikuyo_finance/features/transaction/screens/transaction_upsert_screen.dart';
import 'package:ikuyo_finance/shared/widgets/user_shell.dart';

// * Router instance
GoRouter createAppRouter(
  SupabaseAuthListenable authListenable, {
  required ObjectBoxStorage Function() storage,
  Future<bool> Function(String ulid, {required bool record})? resolveMissed,
}) {
  return GoRouter(
    navigatorKey: AppRoutes.rootNavigatorKey,
    initialLocation: AppRoutes.transactionPath,
    refreshListenable: authListenable,
    redirect: (context, state) {
      final isAuthenticated = authListenable.isAuthenticated;
      final isGoingToAuth =
          state.matchedLocation == AppRoutes.signInPath ||
          state.matchedLocation == AppRoutes.signUpPath;

      // * Redirect ke home jika sudah autentikasi tapi ke auth screen
      if (isAuthenticated && isGoingToAuth) {
        return AppRoutes.transactionPath;
      }

      return null;
    },
    routes: [
      // * Auth routes - fade transition (elegant untuk auth flow)
      GoRoute(
        name: AppRoutes.signInName,
        path: AppRoutes.signInPath,
        pageBuilder: (context, state) => AppPageTransitions.fade(
          key: state.pageKey,
          child: const SignInScreen(),
        ),
      ),
      GoRoute(
        name: AppRoutes.signUpName,
        path: AppRoutes.signUpPath,
        pageBuilder: (context, state) => AppPageTransitions.slideRight(
          key: state.pageKey,
          child: const SignUpScreen(),
        ),
      ),
      // * Main shell dengan navigation bar
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            UserShell(navigationShell: navigationShell),
        branches: [
          // * Transaction Branch
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: AppRoutes.transactionName,
                path: AppRoutes.transactionPath,
                pageBuilder: (context, state) => AppPageTransitions.fadeThrough(
                  key: state.pageKey,
                  child: const TransactionScreen(),
                ),
                routes: [
                  GoRoute(
                    parentNavigatorKey: AppRoutes.rootNavigatorKey,
                    name: AppRoutes.transactionAddName,
                    path: AppRoutes.transactionAddPath,
                    pageBuilder: (context, state) {
                      final transactionToCopy = state.extra as Transaction?;
                      return AppPageTransitions.slideBottom(
                        key: state.pageKey,
                        child: TransactionUpsertScreen(
                          transaction: transactionToCopy,
                          isCopy: transactionToCopy != null,
                        ),
                      );
                    },
                  ),
                  // * Bulk copy transactions - slide from bottom
                  GoRoute(
                    name: AppRoutes.transactionBulkCopyName,
                    path: AppRoutes.transactionBulkCopyPath,
                    pageBuilder: (context, state) =>
                        AppPageTransitions.slideBottom(
                          key: state.pageKey,
                          child: const TransactionBulkCopyScreen(),
                        ),
                  ),
                  // * Edit transaction - slide from right (detail screen)
                  GoRoute(
                    name: AppRoutes.transactionEditName,
                    path: AppRoutes.transactionEditPath,
                    pageBuilder: (context, state) {
                      final transaction = state.extra as Transaction?;
                      return AppPageTransitions.slideRight(
                        key: state.pageKey,
                        child: TransactionUpsertScreen(
                          transaction: transaction,
                        ),
                      );
                    },
                  ),
                  // * Search transaction - slide from right
                  GoRoute(
                    name: AppRoutes.transactionSearchName,
                    path: AppRoutes.transactionSearchPath,
                    pageBuilder: (context, state) =>
                        AppPageTransitions.slideRight(
                          key: state.pageKey,
                          child: const TransactionSearchScreen(),
                        ),
                  ),
                ],
              ),
            ],
          ),
          // * Statistic Branch
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: AppRoutes.statisticName,
                path: AppRoutes.statisticPath,
                pageBuilder: (context, state) => AppPageTransitions.fadeThrough(
                  key: state.pageKey,
                  child: const StatisticScreen(),
                ),
              ),
            ],
          ),
          // * Asset Branch
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: AppRoutes.assetName,
                path: AppRoutes.assetPath,
                pageBuilder: (context, state) => AppPageTransitions.fadeThrough(
                  key: state.pageKey,
                  child: const AssetScreen(),
                ),
                routes: [
                  // * Add asset - slide from bottom
                  GoRoute(
                    name: AppRoutes.assetAddName,
                    path: AppRoutes.assetAddPath,
                    pageBuilder: (context, state) {
                      final assetToCopy = state.extra as Asset?;
                      return AppPageTransitions.slideBottom(
                        key: state.pageKey,
                        child: AssetUpsertScreen(
                          asset: assetToCopy,
                          isCopy: assetToCopy != null,
                        ),
                      );
                    },
                  ),
                  // * Edit asset - slide from right
                  GoRoute(
                    name: AppRoutes.assetEditName,
                    path: AppRoutes.assetEditPath,
                    pageBuilder: (context, state) {
                      final asset = state.extra as Asset?;
                      return AppPageTransitions.slideRight(
                        key: state.pageKey,
                        child: AssetUpsertScreen(asset: asset),
                      );
                    },
                  ),
                  // * Search asset - slide from right
                  GoRoute(
                    name: AppRoutes.assetSearchName,
                    path: AppRoutes.assetSearchPath,
                    pageBuilder: (context, state) =>
                        AppPageTransitions.slideRight(
                          key: state.pageKey,
                          child: const AssetSearchScreen(),
                        ),
                  ),
                ],
              ),
            ],
          ),
          // * Other Branch
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: AppRoutes.otherName,
                path: AppRoutes.otherPath,
                pageBuilder: (context, state) => AppPageTransitions.fadeThrough(
                  key: state.pageKey,
                  child: const OtherScreen(),
                ),
              ),
            ],
          ),
        ],
      ),
      // * Add asset from a form - outside shell (fullscreen)
      GoRoute(
        name: AppRoutes.assetNewName,
        path: AppRoutes.assetNewPath,
        pageBuilder: (context, state) => AppPageTransitions.slideBottom(
          key: state.pageKey,
          child: const AssetUpsertScreen(),
        ),
      ),
      // * Category routes - outside shell (fullscreen)
      GoRoute(
        name: AppRoutes.categoryName,
        path: AppRoutes.categoryPath,
        pageBuilder: (context, state) => AppPageTransitions.slideRight(
          key: state.pageKey,
          child: const CategoryScreen(),
        ),
        routes: [
          // * Add category - slide from bottom
          GoRoute(
            name: AppRoutes.categoryAddName,
            path: AppRoutes.categoryAddPath,
            pageBuilder: (context, state) => AppPageTransitions.slideBottom(
              key: state.pageKey,
              child: const CategoryUpsertScreen(),
            ),
          ),
          // * Edit category - slide from right
          GoRoute(
            name: AppRoutes.categoryEditName,
            path: AppRoutes.categoryEditPath,
            pageBuilder: (context, state) {
              final category = state.extra as Category?;
              return AppPageTransitions.slideRight(
                key: state.pageKey,
                child: CategoryUpsertScreen(category: category),
              );
            },
          ),
          // * Search category - slide from right
          GoRoute(
            name: AppRoutes.categorySearchName,
            path: AppRoutes.categorySearchPath,
            pageBuilder: (context, state) => AppPageTransitions.slideRight(
              key: state.pageKey,
              child: const CategorySearchScreen(),
            ),
          ),
        ],
      ),
      // * Budget routes - outside shell (fullscreen)
      GoRoute(
        name: AppRoutes.budgetName,
        path: AppRoutes.budgetPath,
        pageBuilder: (context, state) => AppPageTransitions.slideRight(
          key: state.pageKey,
          child: const BudgetScreen(),
        ),
        routes: [
          // * Add budget - slide from bottom
          GoRoute(
            name: AppRoutes.budgetAddName,
            path: AppRoutes.budgetAddPath,
            pageBuilder: (context, state) => AppPageTransitions.slideBottom(
              key: state.pageKey,
              child: const BudgetUpsertScreen(),
            ),
          ),
          // * Edit budget - slide from right
          GoRoute(
            name: AppRoutes.budgetEditName,
            path: AppRoutes.budgetEditPath,
            pageBuilder: (context, state) {
              final budget = state.extra as Budget?;
              return AppPageTransitions.slideRight(
                key: state.pageKey,
                child: BudgetUpsertScreen(budget: budget),
              );
            },
          ),
          // * Search budget - slide from right
          GoRoute(
            name: AppRoutes.budgetSearchName,
            path: AppRoutes.budgetSearchPath,
            pageBuilder: (context, state) => AppPageTransitions.slideRight(
              key: state.pageKey,
              child: const BudgetSearchScreen(),
            ),
          ),
        ],
      ),
      // * Setting routes - outside shell (fullscreen)
      GoRoute(
        name: AppRoutes.settingName,
        path: AppRoutes.settingPath,
        pageBuilder: (context, state) => AppPageTransitions.slideRight(
          key: state.pageKey,
          child: const SettingScreen(),
        ),
      ),
      // * Backup routes - outside shell (fullscreen)
      GoRoute(
        name: AppRoutes.backupName,
        path: AppRoutes.backupPath,
        pageBuilder: (context, state) => AppPageTransitions.slideRight(
          key: state.pageKey,
          child: const BackupScreen(),
        ),
      ),
      // * Export routes - outside shell (fullscreen)
      GoRoute(
        name: AppRoutes.exportName,
        path: AppRoutes.exportPath,
        pageBuilder: (context, state) => AppPageTransitions.slideRight(
          key: state.pageKey,
          child: const ExportScreen(),
        ),
      ),
      // * Security settings route - outside shell (fullscreen)
      GoRoute(
        name: AppRoutes.securityName,
        path: AppRoutes.securityPath,
        pageBuilder: (context, state) => AppPageTransitions.slideRight(
          key: state.pageKey,
          child: const SecuritySettingsScreen(),
        ),
      ),
      // * Data check route - outside shell (fullscreen)
      GoRoute(
        name: AppRoutes.dataCheckName,
        path: AppRoutes.dataCheckPath,
        pageBuilder: (context, state) => AppPageTransitions.slideRight(
          key: state.pageKey,
          child: DataCheckScreen(storage: storage()),
        ),
      ),
      GoRoute(
        name: AppRoutes.missedSchedulesName,
        path: AppRoutes.missedSchedulesPath,
        pageBuilder: (context, state) => AppPageTransitions.slideRight(
          key: state.pageKey,
          child: MissedSchedulesScreen(
            storage: storage(),
            // * Scheduler baru diambil saat tombol ditekan
            resolve:
                resolveMissed ??
                (ulid, {required record}) => getIt<AutoTransactionScheduler>()
                    .resolveMissed(ulid, record: record),
          ),
        ),
      ),
      GoRoute(
        name: AppRoutes.orphanTransactionsName,
        path: AppRoutes.orphanTransactionsPath,
        pageBuilder: (context, state) => AppPageTransitions.slideRight(
          key: state.pageKey,
          child: OrphanTransactionsScreen(storage: storage()),
        ),
      ),
      GoRoute(
        name: AppRoutes.databaseCopiesName,
        path: AppRoutes.databaseCopiesPath,
        pageBuilder: (context, state) => AppPageTransitions.slideRight(
          key: state.pageKey,
          child: DatabaseCopiesScreen(
            onRestore: getIt.isRegistered<RestoreCopy>()
                ? getIt<RestoreCopy>()
                : null,
          ),
        ),
      ),
      // * Auto Transaction routes - outside shell (fullscreen)
      GoRoute(
        name: AppRoutes.autoTransactionName,
        path: AppRoutes.autoTransactionPath,
        pageBuilder: (context, state) => AppPageTransitions.slideRight(
          key: state.pageKey,
          child: const AutoTransactionScreen(),
        ),
        routes: [
          // * Add group - slide from bottom
          GoRoute(
            name: AppRoutes.autoGroupAddName,
            path: AppRoutes.autoGroupAddPath,
            pageBuilder: (context, state) => AppPageTransitions.slideBottom(
              key: state.pageKey,
              child: const AutoTransactionGroupUpsertScreen(),
            ),
          ),
          // * Edit group - slide from right
          GoRoute(
            name: AppRoutes.autoGroupEditName,
            path: AppRoutes.autoGroupEditPath,
            pageBuilder: (context, state) => AppPageTransitions.slideRight(
              key: state.pageKey,
              child: AutoTransactionGroupUpsertScreen(
                group: state.extra as AutoTransactionGroup?,
              ),
            ),
          ),
          // * Item list for a group - slide from right
          GoRoute(
            name: AppRoutes.autoItemListName,
            path: AppRoutes.autoItemListPath,
            pageBuilder: (context, state) => AppPageTransitions.slideRight(
              key: state.pageKey,
              child: AutoTransactionItemListScreen(
                group: state.extra as AutoTransactionGroup,
              ),
            ),
            routes: [
              // * Add item - slide from bottom
              GoRoute(
                name: AppRoutes.autoItemAddName,
                path: AppRoutes.autoItemAddPath,
                pageBuilder: (context, state) => AppPageTransitions.slideBottom(
                  key: state.pageKey,
                  child: AutoTransactionItemUpsertScreen(
                    group: state.extra as AutoTransactionGroup,
                  ),
                ),
              ),
              // * Edit item - slide from right
              GoRoute(
                name: AppRoutes.autoItemEditName,
                path: AppRoutes.autoItemEditPath,
                pageBuilder: (context, state) => AppPageTransitions.slideRight(
                  key: state.pageKey,
                  child: AutoTransactionItemUpsertScreen(
                    group:
                        (state.extra as Map<String, dynamic>)['group']
                            as AutoTransactionGroup,
                    item:
                        (state.extra as Map<String, dynamic>)['item']
                            as AutoTransactionItem,
                  ),
                ),
              ),
            ],
          ),
          // * Log screen for a group - slide from right
          GoRoute(
            name: AppRoutes.autoLogName,
            path: AppRoutes.autoLogPath,
            pageBuilder: (context, state) => AppPageTransitions.slideRight(
              key: state.pageKey,
              child: AutoTransactionLogScreen(
                group: state.extra as AutoTransactionGroup,
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
