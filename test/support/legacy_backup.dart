// Pembuat backup format lama dari entity (ekspor v1.1.1), hanya untuk test
// yang membandingkan data lama kolom demi kolom.
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/backup/models/backup_data.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';

CategoryBackup legacyCategory(Category category) => CategoryBackup(
  ulid: category.ulid,
  parentUlid: category.parent.target?.ulid,
  name: category.name,
  type: category.type,
  icon: category.icon,
  color: category.color,
  createdAt: category.createdAt,
  updatedAt: category.updatedAt,
);

AssetBackup legacyAsset(Asset asset) => AssetBackup(
  ulid: asset.ulid,
  name: asset.name,
  type: asset.type,
  balance: asset.balance,
  icon: asset.icon,
  createdAt: asset.createdAt,
  updatedAt: asset.updatedAt,
);

TransactionBackup legacyTransaction(Transaction transaction) =>
    TransactionBackup(
      ulid: transaction.ulid,
      assetUlid: transaction.asset.target!.ulid,
      categoryUlid: transaction.category.target?.ulid,
      type: transaction.direction.index,
      amount: transaction.amount,
      transactionDate: transaction.transactionDate,
      description: transaction.description,
      imagePath: transaction.imagePath,
      createdAt: transaction.createdAt,
      updatedAt: transaction.updatedAt,
    );

BudgetBackup legacyBudget(Budget budget) => BudgetBackup(
  ulid: budget.ulid,
  categoryUlid: budget.category.target!.ulid,
  amountLimit: budget.amountLimit,
  period: budget.period,
  startDate: budget.startDate,
  endDate: budget.endDate,
  createdAt: budget.createdAt,
  updatedAt: budget.updatedAt,
);

AutoGroupBackup legacyAutoGroup(AutoTransactionGroup group) => AutoGroupBackup(
  ulid: group.ulid,
  name: group.name,
  description: group.description,
  isActive: group.isActive,
  isPaused: group.isPaused,
  pauseStartAt: group.pauseStartAt,
  pauseEndAt: group.pauseEndAt,
  frequency: group.frequency,
  scheduleHour: group.scheduleHour,
  scheduleMinute: group.scheduleMinute,
  dayOfWeek: group.dayOfWeek,
  dayOfMonth: group.dayOfMonth,
  monthOfYear: group.monthOfYear,
  intervalDays: group.intervalDays,
  activeDaysMask: group.activeDaysMask,
  startDate: group.startDate,
  endDate: group.endDate,
  nextExecutedAt: group.nextExecutedAt,
  lastExecutedAt: group.lastExecutedAt,
  createdAt: group.createdAt,
  updatedAt: group.updatedAt,
);

AutoItemBackup legacyAutoItem(AutoTransactionItem item) => AutoItemBackup(
  ulid: item.ulid,
  groupUlid: item.group.target!.ulid,
  transactionUlid: item.transaction.target!.ulid,
  isActive: item.isActive,
  sortOrder: item.sortOrder,
  createdAt: item.createdAt,
  updatedAt: item.updatedAt,
);

AutoLogBackup legacyAutoLog(AutoTransactionLog log) => AutoLogBackup(
  ulid: log.ulid,
  groupUlid: log.group.target!.ulid,
  scheduledAt: log.scheduledAt,
  executedAt: log.executedAt,
  status: log.status,
  successCount: log.successCount,
  failureCount: log.failureCount,
  errorMessage: log.errorMessage,
  createdAt: log.createdAt,
  updatedAt: log.updatedAt,
);
