import 'package:flutter/widgets.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';

extension TransactionTotalsExtension on BuildContext {
  /// Total dalam mata uang utama; [net] berarti pemasukan dikurangi pengeluaran
  MoneyTotal totalOfTransactions(
    Iterable<Transaction> rows, {
    bool net = false,
  }) {
    final bag = MoneyBag();
    for (final t in rows) {
      bag.add(
        currencyOf(t.asset.target?.currency),
        net && t.isExpense ? -t.amountMinor! : t.amountMinor!,
      );
    }
    return totalOf(bag);
  }
}
