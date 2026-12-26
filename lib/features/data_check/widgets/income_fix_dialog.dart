import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/extensions/currency_extension.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/features/asset/services/asset_balance.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/data_check/services/data_fixes.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

/// Menanyakan pemasukan tanpa kategori. Tidak ada pilihan bawaan; true kalau
/// ada yang diubah.
Future<bool> showIncomeFixDialog(
  BuildContext context,
  Store store,
  Transaction transaction,
) async {
  final label = transaction.description ?? '';
  final direction = await showDialog<CategoryType>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(LocaleKeys.dataCheckFixIncomeTitle.tr()),
      content: Text(
        [
          if (label.isNotEmpty) label,
          context.formatMinor(
            transaction.amountMinor,
            context.currencyOf(transaction.asset.target?.currency),
          ),
          DateFormat.yMMMd(
            context.locale.toString(),
          ).format(transaction.transactionDate ?? transaction.createdAt),
        ].join('\n'),
      ),
      actions: [
        TextButton(
          key: const Key('fix_later'),
          onPressed: () => Navigator.pop(context),
          child: Text(LocaleKeys.dataCheckFixLater.tr()),
        ),
        TextButton(
          key: const Key('fix_is_expense'),
          onPressed: () => Navigator.pop(context, CategoryType.expense),
          child: Text(LocaleKeys.dataCheckFixIsExpense.tr()),
        ),
        TextButton(
          key: const Key('fix_is_income'),
          onPressed: () => Navigator.pop(context, CategoryType.income),
          child: Text(LocaleKeys.dataCheckFixIsIncome.tr()),
        ),
      ],
    ),
  );
  if (direction == null || !context.mounted) return false;

  final fixes = DataFixes(store);
  if (direction == CategoryType.income) {
    fixes.confirmIncome(transaction.ulid);
    return true;
  }

  final asset = transaction.asset.target;
  if (asset == null) {
    fixes.convertToExpense(transaction.ulid, keepBalance: false);
    return true;
  }

  // * Dua hasil ditunjukkan sebelum dikonfirmasi
  fillBalances(store, [asset]);
  final current = asset.balanceMinor!;
  final reduced = current - 2 * transaction.amountMinor!;
  final keep = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(LocaleKeys.dataCheckFixExpenseTitle.tr()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton(
            key: const Key('fix_keep_balance'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              LocaleKeys.dataCheckFixKeepBalance.tr(
                namedArgs: {
                  'asset': asset.name,
                  'balance': context.formatMinor(
                    current,
                    context.currencyOf(asset.currency),
                  ),
                },
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('fix_reduce_balance'),
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              LocaleKeys.dataCheckFixReduceBalance.tr(
                namedArgs: {
                  'asset': asset.name,
                  'balance': context.formatMinor(
                    reduced,
                    context.currencyOf(asset.currency),
                  ),
                },
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(LocaleKeys.dataCheckFixLater.tr()),
        ),
      ],
    ),
  );
  if (keep == null) return false;
  fixes.convertToExpense(transaction.ulid, keepBalance: keep);
  return true;
}
