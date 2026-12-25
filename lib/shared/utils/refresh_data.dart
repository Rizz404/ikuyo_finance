import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ikuyo_finance/features/asset/bloc/asset_bloc.dart';
import 'package:ikuyo_finance/features/budget/bloc/budget_bloc.dart';
import 'package:ikuyo_finance/features/statistic/bloc/statistic_bloc.dart';
import 'package:ikuyo_finance/features/transaction/bloc/transaction_bloc.dart';

/// Muat ulang semua tampilan setelah data ditulis di luar bloc-nya
void refreshData(BuildContext context) {
  context.read<TransactionBloc>().add(const TransactionFetched());
  context.read<AssetBloc>().add(const AssetRefreshed());
  context.read<BudgetBloc>().add(const BudgetRefreshed());
  context.read<StatisticBloc>().add(const StatisticRefreshed());
}
