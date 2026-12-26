import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/core/extensions/theme_extension.dart';
import 'package:ikuyo_finance/shared/widgets/app_text.dart';

/// Keterangan di bawah total: tanggal kurs untuk angka perkiraan, atau sebab
/// totalnya ditampilkan per mata uang. Kosong kalau tidak ada yang dikonversi
class RateNote extends StatelessWidget {
  final MoneyTotal total;
  final Color? color;

  const RateNote(this.total, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final rates = context.watch<CurrencyCubit>().state.rates;
    final String text;
    if (total.amount == null) {
      text = LocaleKeys.currencyRatesMissing.tr();
    } else if (total.estimated && rates != null) {
      text = LocaleKeys.currencyEstimate.tr(
        namedArgs: {
          'date': DateFormat.yMMMd(
            context.locale.toString(),
          ).add_Hm().format(rates.fetchedAt),
        },
      );
    } else {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: AppText(
        text,
        style: AppTextStyle.labelSmall,
        color: color ?? context.colors.textSecondary,
      ),
    );
  }
}

/// Keterangan sekali di atas daftar berisi data campuran: tanggal kurs, atau
/// kalau kursnya tidak ada, sebab daftarnya dikelompokkan per mata uang
class MixedCurrencyNote extends StatelessWidget {
  final bool show;

  /// Daftarnya diurutkan atau difilter menurut nominal
  final bool byAmount;

  const MixedCurrencyNote({super.key, this.show = true, this.byAmount = true});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<CurrencyCubit>();
    if (!show || !cubit.hasOtherCurrencies) return const SizedBox.shrink();
    final rates = cubit.state.rates;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: AppText(
        rates == null && !byAmount
            ? LocaleKeys.currencyRatesMissing.tr()
            : rates == null
            ? LocaleKeys.currencyListNotFiltered.tr(
                namedArgs: {
                  'code': cubit.state.currentCurrency.name.toUpperCase(),
                },
              )
            : LocaleKeys.currencyEstimate.tr(
                namedArgs: {
                  'date': DateFormat.yMMMd(
                    context.locale.toString(),
                  ).add_Hm().format(rates.fetchedAt),
                },
              ),
        style: AppTextStyle.labelSmall,
        color: context.colors.textSecondary,
      ),
    );
  }
}
