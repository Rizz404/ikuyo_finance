import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:go_router/go_router.dart';
import 'package:ikuyo_finance/core/extensions/navigator_extension.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/core/router/app_routes.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/asset/services/asset_balance.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';
import 'package:ikuyo_finance/features/data_check/services/data_inspector.dart';
import 'package:ikuyo_finance/features/data_check/widgets/income_fix_dialog.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/shared/utils/refresh_data.dart';
import 'package:ikuyo_finance/shared/widgets/app_text.dart';
import 'package:ikuyo_finance/shared/widgets/screen_wrapper.dart';

/// Daftar data yang perlu diperbaiki; mengetuk baris membuka layar ubahnya
class DataCheckScreen extends StatefulWidget {
  final ObjectBoxStorage storage;

  const DataCheckScreen({super.key, required this.storage});

  @override
  State<DataCheckScreen> createState() => _DataCheckScreenState();
}

class _DataCheckScreenState extends State<DataCheckScreen> {
  late List<DataIssue> _issues = _inspect();

  List<DataIssue> _inspect() => inspectData(widget.storage.store).issues;

  /// Nilai nominal disimpan dalam satuan terkecil
  String? _value(DataIssue issue) => switch (issue.kind) {
    DataIssueKind.amountNotPositive ||
    DataIssueKind.amountOverLimit ||
    DataIssueKind.uncategorizedIncome => context.formatMinor(
      int.parse(issue.value!),
      _currencyOf(issue.source),
    ),
    _ => issue.value,
  };

  CurrencyCode _currencyOf(Object source) => switch (source) {
    final Asset a => context.currencyOf(a.currency),
    final Transaction t => context.currencyOf(t.asset.target?.currency),
    final AutoTransactionItem i => context.currencyOf(i.asset.target?.currency),
    final Budget b => CurrencyCode.values.byName(
      b.currency ?? context.mainCurrency.name,
    ),
    _ => context.mainCurrency,
  };

  void _reinspect() {
    if (mounted) setState(() => _issues = _inspect());
  }

  Future<void> _open(DataIssue issue) async {
    // * Dua kasus punya tindakannya sendiri, bukan layar ubah
    if (issue.kind == DataIssueKind.uncategorizedIncome) {
      final changed = await showIncomeFixDialog(
        context,
        widget.storage.store,
        issue.source as Transaction,
      );
      if (changed && mounted) {
        refreshData(context);
        _reinspect();
      }
      return;
    }
    if (issue.kind == DataIssueKind.missingAsset) {
      await context.pushNamed(AppRoutes.orphanTransactionsName);
      _reinspect();
      return;
    }
    // * Layar ubah transaksi & aset milik tab utama; push dari luar tab membuat
    // * navigator ganda, jadi pindah ke tabnya
    switch (issue.source) {
      case final Asset a:
        // * Formulir aset menampilkan saldo terhitung
        fillBalances(widget.storage.store, [a]);
        context.goNamed(AppRoutes.assetEditName, extra: a);
        return;
      case final Transaction t:
        context.goNamed(AppRoutes.transactionEditName, extra: t);
        return;
    }
    final (String, Object)? target = switch (issue.source) {
      final Category c => (AppRoutes.categoryEditName, c),
      final Budget b => (AppRoutes.budgetEditName, b),
      final AutoTransactionGroup g => (AppRoutes.autoGroupEditName, g),
      final AutoTransactionItem i when i.group.target != null => (
        AppRoutes.autoItemEditName,
        {'group': i.group.target!, 'item': i},
      ),
      _ => null,
    };
    if (target == null) return;
    // * Periksa ulang setelah kembali dari layar ubah
    await context.pushNamed(target.$1, extra: target.$2);
    _reinspect();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(LocaleKeys.dataCheckTitle.tr()),
        centerTitle: true,
        actions: [
          IconButton(
            key: const Key('data_check_copies'),
            icon: const Icon(Icons.save_outlined),
            tooltip: LocaleKeys.dataMigrationCopiesTitle.tr(),
            onPressed: context.pushToDatabaseCopies,
          ),
        ],
      ),
      body: ScreenWrapper(
        child: _issues.isEmpty
            ? Center(child: AppText(LocaleKeys.dataCheckEmpty.tr()))
            : ListView.builder(
                itemCount: _issues.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AppText(LocaleKeys.dataCheckIntro.tr()),
                    );
                  }
                  final issue = _issues[index - 1];
                  final entity =
                      '${LocaleKeys.dataCheckEntity}.${issue.entity.name}'.tr();
                  final name = issue.label.isEmpty
                      ? LocaleKeys.dataCheckUnnamed.tr()
                      : issue.label;
                  return ListTile(
                    title: Text(
                      '$entity: $name',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      [
                        '${LocaleKeys.dataCheckIssue}.${issue.kind.name}'.tr(),
                        ?_value(issue),
                      ].join(' · '),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(issue),
                  );
                },
              ),
      ),
    );
  }
}
