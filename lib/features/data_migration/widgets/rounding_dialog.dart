import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_converter.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';

/// Satu baris pembulatan: angka tersimpan, yang tampil sekarang, dan yang baru
class RoundingTile extends StatelessWidget {
  final CurrencyCode currency;
  final RoundingItem item;

  const RoundingTile({super.key, required this.currency, required this.item});

  @override
  Widget build(BuildContext context) {
    final target = Currency.getByCode(currency);
    String money(double value) =>
        CurrencyConverter.format(amount: value, currency: target);
    final entity = '${LocaleKeys.dataCheckEntity}.${item.entity.name}'.tr();

    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(
        '$entity: '
        '${item.label.isEmpty ? LocaleKeys.dataCheckUnnamed.tr() : item.label}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        LocaleKeys.dataMigrationRoundingRow.tr(
          namedArgs: {
            'stored': '${item.value}',
            'shown': money(item.value),
            'next': money(minorToAmount(item.minor, target.decimalDigits)),
          },
        ),
      ),
    );
  }
}

/// Selisih pembulatan yang pindah ke saldo awal, dalam satuan terkecil
String openingShiftText(CurrencyCode currency, String name, double shift) {
  final target = Currency.getByCode(currency);
  final amount = shift / math.pow(10, target.decimalDigits);
  return LocaleKeys.dataMigrationOpeningShift.tr(
    namedArgs: {
      'asset': name,
      'amount':
          '${amount > 0 ? '+' : ''}${amount.toStringAsFixed(target.decimalDigits + 2)}',
    },
  );
}

/// Persetujuan pembulatan untuk impor backup lama
Future<bool> showRoundingDialog(
  BuildContext context,
  CurrencyCode currency,
  List<RoundingItem> items,
) async {
  final approved = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(LocaleKeys.dataMigrationRoundingTitle.tr()),
      content: SizedBox(
        width: double.maxFinite,
        height: 360,
        child: ListView.builder(
          itemCount: items.length + 1,
          itemBuilder: (context, index) => index == 0
              ? Text(LocaleKeys.dataMigrationRoundingIntro.tr())
              : RoundingTile(currency: currency, item: items[index - 1]),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(LocaleKeys.dataMigrationCancel.tr()),
        ),
        FilledButton(
          key: const Key('rounding_approve'),
          onPressed: () => Navigator.pop(context, true),
          child: Text(LocaleKeys.dataMigrationRoundingApprove.tr()),
        ),
      ],
    ),
  );
  return approved ?? false;
}
