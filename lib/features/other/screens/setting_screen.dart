import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/features/statistic/bloc/statistic_bloc.dart';
import 'package:ikuyo_finance/features/transaction/bloc/transaction_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/locale/cubit/locale_cubit.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/core/theme/cubit/theme_cubit.dart';
import 'package:ikuyo_finance/core/utils/toast_helper.dart';
import 'package:ikuyo_finance/features/asset/bloc/asset_bloc.dart';
import 'package:ikuyo_finance/features/budget/bloc/budget_bloc.dart';
import 'package:ikuyo_finance/features/other/widgets/setting_group.dart';
import 'package:ikuyo_finance/features/other/widgets/setting_tile.dart';
import 'package:ikuyo_finance/shared/widgets/app_text.dart';
import 'package:ikuyo_finance/shared/widgets/screen_wrapper.dart';

class SettingScreen extends StatelessWidget {
  const SettingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: AppText(
          LocaleKeys.otherSettingTitle.tr(),
          style: AppTextStyle.titleLarge,
          fontWeight: FontWeight.bold,
        ),
        centerTitle: true,
      ),
      body: ScreenWrapper(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // * Tampilan Settings Group
              SettingGroup(
                title: LocaleKeys.otherSettingAppearance.tr(),
                children: [
                  BlocBuilder<ThemeCubit, ThemeState>(
                    builder: (context, state) {
                      return ThemeSettingTile(
                        currentMode: state.themeMode,
                        onChanged: (mode) {
                          context.read<ThemeCubit>().setThemeMode(mode);
                        },
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // * Mata Uang Settings Group
              SettingGroup(
                title: LocaleKeys.otherSettingCurrency.tr(),
                children: [
                  BlocBuilder<CurrencyCubit, CurrencyState>(
                    builder: (context, state) {
                      final currencyCubit = context.read<CurrencyCubit>();
                      return CurrencySettingTile(
                        currentCurrency: state.currentCurrency,
                        availableCurrencies: currencyCubit.availableCurrencies,
                        onChanged: (newCurrency) =>
                            _handleCurrencyChange(context, state, newCurrency),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // * Bahasa Settings Group
              SettingGroup(
                title: LocaleKeys.otherSettingLanguage.tr(),
                children: [
                  BlocBuilder<LocaleCubit, LocaleState>(
                    builder: (context, state) {
                      final localeCubit = context.read<LocaleCubit>();
                      return LanguageSettingTile(
                        currentLocale: state.currentLocale,
                        availableLocales: localeCubit.availableLocales,
                        onChanged: (newLocale) async {
                          await localeCubit.setLocale(newLocale);
                          if (context.mounted) {
                            await context.setLocale(newLocale.locale);
                          }
                        },
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // TODO: Tambahkan group pengaturan lainnya di sini
              // * Contoh: Notifikasi, Keamanan, Data, dll
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleCurrencyChange(
    BuildContext context,
    CurrencyState currentState,
    CurrencyCode newCurrency,
  ) async {
    if (newCurrency == currentState.currentCurrency) return;

    final cubit = context.read<CurrencyCubit>();
    final changed = await cubit.setCurrency(newCurrency);
    if (!context.mounted) return;
    if (!changed) {
      ToastHelper.instance.showWarning(
        context: context,
        title: LocaleKeys.currencyChangeFailed.tr(),
      );
      return;
    }
    await _offerEmptyAssets(context, cubit, newCurrency);
    if (!context.mounted) return;
    // * Total, progres anggaran, dan statistik dihitung ulang
    context.read<AssetBloc>().add(const AssetRefreshed());
    context.read<BudgetBloc>().add(const BudgetRefreshed());
    context.read<TransactionBloc>().add(const TransactionRefreshed());
    context.read<StatisticBloc>().add(const StatisticRefreshed());

    ToastHelper.instance.showSuccess(
      context: context,
      title: LocaleKeys.currencyMainChanged.tr(),
    );
  }

  // * Aset tanpa riwayat dan bersaldo nol tidak berubah tanpa persetujuan
  Future<void> _offerEmptyAssets(
    BuildContext context,
    CurrencyCubit cubit,
    CurrencyCode code,
  ) async {
    final count = cubit.emptyAssetsNotIn(code);
    if (count == 0) return;
    final args = {'count': '$count', 'code': code.name.toUpperCase()};
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(LocaleKeys.currencyEmptyAssetsAsk.tr(namedArgs: args)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(LocaleKeys.currencyEmptyAssetsKeep.tr()),
          ),
          FilledButton(
            key: const Key('empty_assets_change'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(LocaleKeys.currencyEmptyAssetsChange.tr()),
          ),
        ],
      ),
    );
    if (agreed == true) cubit.useCurrencyForEmptyAssets(code);
  }
}
