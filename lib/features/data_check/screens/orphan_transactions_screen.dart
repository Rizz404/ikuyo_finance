import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/extensions/currency_extension.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/data_check/services/data_fixes.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/shared/utils/refresh_data.dart';
import 'package:ikuyo_finance/shared/widgets/screen_wrapper.dart';

/// Transaksi tanpa aset: pindahkan (saldo aset tetap), hapus, atau biarkan
class OrphanTransactionsScreen extends StatefulWidget {
  final ObjectBoxStorage storage;

  const OrphanTransactionsScreen({super.key, required this.storage});

  @override
  State<OrphanTransactionsScreen> createState() =>
      _OrphanTransactionsScreenState();
}

class _OrphanTransactionsScreenState extends State<OrphanTransactionsScreen> {
  final _selected = <String>{};
  String? _assetUlid;
  late List<Transaction> _rows = _load();

  List<Transaction> _load() => [
    for (final t in widget.storage.box<Transaction>().getAll())
      if (t.deletedAt == null && t.asset.target == null) t,
  ];

  void _done() {
    refreshData(context);
    setState(() {
      _selected.clear();
      _rows = _load();
    });
  }

  void _move() {
    DataFixes(widget.storage.store).moveToAsset(_selected, _assetUlid!);
    _done();
  }

  Future<void> _delete() async {
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(
          LocaleKeys.dataCheckOrphanDeleteConfirm.tr(
            namedArgs: {'count': '${_selected.length}'},
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(LocaleKeys.dataCheckFixLater.tr()),
          ),
          FilledButton(
            key: const Key('orphan_delete_confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(LocaleKeys.dataCheckOrphanDelete.tr()),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted) return;
    DataFixes(widget.storage.store).deleteOrphans(_selected);
    _done();
  }

  @override
  Widget build(BuildContext context) {
    final assets = [
      for (final a in widget.storage.box<Asset>().getAll())
        // * Tanpa konversi: hanya aset bermata uang sama
        if (a.deletedAt == null &&
            context.currencyOf(a.currency) == context.legacyCurrency)
          a,
    ];
    final date = DateFormat.yMMMd(context.locale.toString());

    return Scaffold(
      appBar: AppBar(
        title: Text(LocaleKeys.dataCheckOrphanTitle.tr()),
        centerTitle: true,
      ),
      body: ScreenWrapper(
        child: _rows.isEmpty
            ? Center(child: Text(LocaleKeys.dataCheckOrphanEmpty.tr()))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(LocaleKeys.dataCheckOrphanNote.tr()),
                  Text(
                    LocaleKeys.currencyOrphanOnly.tr(
                      namedArgs: {
                        'code': context.legacyCurrency.name.toUpperCase(),
                      },
                    ),
                  ),
                  CheckboxListTile(
                    key: const Key('orphan_select_all'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(LocaleKeys.dataCheckOrphanSelectAll.tr()),
                    value: _selected.length == _rows.length,
                    onChanged: (all) => setState(() {
                      _selected.clear();
                      if (all ?? false) {
                        _selected.addAll(_rows.map((t) => t.ulid));
                      }
                    }),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.builder(
                      itemCount: _rows.length,
                      itemBuilder: (context, index) {
                        final t = _rows[index];
                        final label = t.description ?? '';
                        return CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            label.isEmpty
                                ? LocaleKeys.dataCheckUnnamed.tr()
                                : label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${date.format(t.transactionDate ?? t.createdAt)} · '
                            '${t.isExpense ? '-' : '+'}'
                            '${context.formatMinor(t.amountMinor, context.legacyCurrency)}',
                          ),
                          value: _selected.contains(t.ulid),
                          onChanged: (on) => setState(
                            () => (on ?? false)
                                ? _selected.add(t.ulid)
                                : _selected.remove(t.ulid),
                          ),
                        );
                      },
                    ),
                  ),
                  DropdownButton<String>(
                    key: const Key('orphan_asset'),
                    isExpanded: true,
                    value: _assetUlid,
                    hint: Text(LocaleKeys.dataCheckOrphanAsset.tr()),
                    items: [
                      for (final a in assets)
                        DropdownMenuItem(value: a.ulid, child: Text(a.name)),
                    ],
                    onChanged: (ulid) => setState(() => _assetUlid = ulid),
                  ),
                  FilledButton(
                    key: const Key('orphan_move'),
                    onPressed: _selected.isEmpty || _assetUlid == null
                        ? null
                        : _move,
                    child: Text(LocaleKeys.dataCheckOrphanMove.tr()),
                  ),
                  TextButton(
                    key: const Key('orphan_delete'),
                    onPressed: _selected.isEmpty ? null : _delete,
                    child: Text(LocaleKeys.dataCheckOrphanDelete.tr()),
                  ),
                ],
              ),
      ),
    );
  }
}
