import 'package:flutter/widgets.dart';

/// * Centralized route definitions
/// Contains all route names, paths, and navigation keys
final class AppRoutes {
  AppRoutes._(); // * Private constructor - prevent instantiation

  // * Navigator Keys (only root and shell needed)
  static final GlobalKey<NavigatorState> rootNavigatorKey =
      GlobalKey<NavigatorState>(debugLabel: 'root');
  static final GlobalKey<NavigatorState> shellNavigatorKey =
      GlobalKey<NavigatorState>(debugLabel: 'shell');

  // * Auth Routes
  static const String signInName = 'sign-in';
  static const String signInPath = '/sign-in';

  static const String signUpName = 'sign-up';
  static const String signUpPath = '/sign-up';

  // * Transaction Routes
  static const String transactionName = 'transaction';
  static const String transactionPath = '/';

  static const String transactionAddName = 'transaction-add';
  static const String transactionAddPath = 'transaction/add';

  static const String transactionBulkCopyName = 'transaction-bulk-copy';
  static const String transactionBulkCopyPath = 'transaction/bulk-copy';

  static const String transactionEditName = 'transaction-edit';
  static const String transactionEditPath = 'transaction/edit';

  static const String transactionSearchName = 'transaction-search';
  static const String transactionSearchPath = 'transaction/search';

  // * Statistic Routes
  static const String statisticName = 'statistic';
  static const String statisticPath = '/statistic';

  // * Asset Routes
  static const String assetName = 'asset';
  static const String assetPath = '/asset';

  static const String assetAddName = 'asset-add';
  static const String assetAddPath = 'add';

  // * Tambah aset dari formulir di luar tab Aset; mendorong rute milik tab dari
  // * sana membuat navigator tab ganda
  static const String assetNewName = 'asset-new';
  static const String assetNewPath = '/asset-new';

  static const String assetEditName = 'asset-edit';
  static const String assetEditPath = 'edit';

  static const String assetSearchName = 'asset-search';
  static const String assetSearchPath = 'search';

  // * Other Routes
  static const String otherName = 'other';
  static const String otherPath = '/other';

  // * Setting Routes
  static const String settingName = 'setting';
  static const String settingPath = '/setting';

  // * Category Routes
  static const String categoryName = 'category';
  static const String categoryPath = '/categories';

  static const String categoryAddName = 'category-add';
  static const String categoryAddPath = 'add';

  static const String categoryEditName = 'category-edit';
  static const String categoryEditPath = 'edit';

  static const String categorySearchName = 'category-search';
  static const String categorySearchPath = 'search';

  // * Budget Routes
  static const String budgetName = 'budget';
  static const String budgetPath = '/budget';

  static const String budgetAddName = 'budget-add';
  static const String budgetAddPath = 'add';

  static const String budgetEditName = 'budget-edit';
  static const String budgetEditPath = 'edit';

  static const String budgetSearchName = 'budget-search';
  static const String budgetSearchPath = 'search';

  // * Backup Routes
  static const String backupName = 'backup';
  static const String backupPath = '/backup';

  // * Security Routes
  static const String securityName = 'security';
  static const String securityPath = '/security';

  static const String lockName = 'lock';
  static const String lockPath = '/lock';

  // * Auto Transaction Routes
  static const String autoTransactionName = 'auto-transaction';
  static const String autoTransactionPath = '/auto-transaction';

  static const String autoGroupAddName = 'auto-group-add';
  static const String autoGroupAddPath = 'add';

  static const String autoGroupEditName = 'auto-group-edit';
  static const String autoGroupEditPath = 'edit';

  static const String autoItemListName = 'auto-item-list';
  static const String autoItemListPath = 'items';

  static const String autoItemAddName = 'auto-item-add';
  static const String autoItemAddPath = 'add';

  static const String autoItemEditName = 'auto-item-edit';
  static const String autoItemEditPath = 'edit';

  static const String autoLogName = 'auto-log';
  static const String autoLogPath = 'logs';

  // * Data Check Routes
  static const String dataCheckName = 'data-check';
  static const String dataCheckPath = '/data-check';

  // * Data Migration Routes
  static const String missedSchedulesName = 'missed-schedules';
  static const String missedSchedulesPath = '/missed-schedules';
  static const String orphanTransactionsName = 'orphan-transactions';
  static const String orphanTransactionsPath = '/orphan-transactions';
  static const String databaseCopiesName = 'database-copies';
  static const String databaseCopiesPath = '/database-copies';

  // * Export Routes
  static const String exportName = 'export';
  static const String exportPath = '/export';
}
