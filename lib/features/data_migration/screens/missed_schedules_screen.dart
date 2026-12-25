import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/features/asset/bloc/asset_bloc.dart';
import 'package:ikuyo_finance/features/auto_transaction/bloc/auto_transaction_bloc.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_scheduler.dart';
import 'package:ikuyo_finance/features/budget/bloc/budget_bloc.dart';
import 'package:ikuyo_finance/features/statistic/bloc/statistic_bloc.dart';
import 'package:ikuyo_finance/features/transaction/bloc/transaction_bloc.dart';
import 'package:ikuyo_finance/shared/widgets/screen_wrapper.dart';

/// Grup yang menunggu pilihan atas jadwal yang terlewat
List<AutoTransactionGroup> waitingGroups(ObjectBoxStorage storage) => [
  for (final group in storage.box<AutoTransactionGroup>().getAll())
    if (group.deletedAt == null && (group.missedPending ?? false)) group,
];

class MissedSchedulesScreen extends StatefulWidget {
  final ObjectBoxStorage storage;
  final Future<bool> Function(String ulid, {required bool record}) resolve;

  const MissedSchedulesScreen({
    super.key,
    required this.storage,
    required this.resolve,
  });

  @override
  State<MissedSchedulesScreen> createState() => _MissedSchedulesScreenState();
}

class _MissedSchedulesScreenState extends State<MissedSchedulesScreen> {
  bool _busy = false;

  Future<void> _choose(
    AutoTransactionGroup group, {
    required bool record,
  }) async {
    setState(() => _busy = true);
    final saved = await widget.resolve(group.ulid, record: record);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(LocaleKeys.dataMigrationMissedFailed.tr())),
      );
    }
    context.read<TransactionBloc>().add(const TransactionFetched());
    context.read<AssetBloc>().add(const AssetRefreshed());
    context.read<BudgetBloc>().add(const BudgetRefreshed());
    context.read<StatisticBloc>().add(const StatisticRefreshed());
    context.read<AutoTransactionBloc>().add(const AutoGroupFetched());
  }

  @override
  Widget build(BuildContext context) {
    final groups = waitingGroups(widget.storage);
    final date = DateFormat.yMMMd(context.locale.toString());

    return Scaffold(
      appBar: AppBar(
        title: Text(LocaleKeys.dataMigrationMissedTitle.tr()),
        centerTitle: true,
      ),
      body: ScreenWrapper(
        child: groups.isEmpty
            ? Center(child: Text(LocaleKeys.dataMigrationMissedDone.tr()))
            : ListView(
                children: [
                  Text(LocaleKeys.dataMigrationMissedIntro.tr()),
                  if (_busy) const LinearProgressIndicator(),
                  for (final group in groups) _card(group, date),
                ],
              ),
      ),
    );
  }

  Widget _card(AutoTransactionGroup group, DateFormat date) {
    final ticks = missedTicks(group);
    return Card(
      key: Key('missed_${group.ulid}'),
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(group.name, style: Theme.of(context).textTheme.titleMedium),
            if (ticks.isNotEmpty)
              Text(
                LocaleKeys.dataMigrationMissedCount.tr(
                  namedArgs: {
                    'count': '${ticks.length}',
                    'from': date.format(ticks.first),
                    'to': date.format(ticks.last),
                  },
                ),
              ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _busy ? null : () => _choose(group, record: false),
                  child: Text(LocaleKeys.dataMigrationMissedSkip.tr()),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _busy ? null : () => _choose(group, record: true),
                  child: Text(LocaleKeys.dataMigrationMissedRecord.tr()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
