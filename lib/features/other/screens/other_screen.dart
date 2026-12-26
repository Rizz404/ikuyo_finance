import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/core/extensions/navigator_extension.dart';
import 'package:ikuyo_finance/core/extensions/theme_extension.dart';
import 'package:ikuyo_finance/core/utils/toast_helper.dart';
import 'package:ikuyo_finance/features/other/widgets/other_card.dart';
import 'package:ikuyo_finance/shared/widgets/app_image.dart';
import 'package:ikuyo_finance/shared/widgets/screen_wrapper.dart';

class OtherScreen extends StatelessWidget {
  const OtherScreen({super.key});

  void _showComingSoon(BuildContext context) {
    ToastHelper.instance.showInfo(
      context: context,
      title: LocaleKeys.otherScreenComingSoon.tr(),
      description: LocaleKeys.otherScreenFeatureInDevelopment.tr(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      appBar: AppBar(
        title: Text(LocaleKeys.otherScreenTitle.tr()),
        centerTitle: true,
      ),
      body: ScreenWrapper(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // * Brand Image Header
              const SizedBox(height: 8),
              AppImage(
                assetPath: 'assets/images/brand-img.png',
                size: ImageSize.fullWidth,
                shape: ImageShape.rectangle,
                fit: BoxFit.cover,
                showBorder: false,
              ),
              const SizedBox(height: 16),
              Text(
                LocaleKeys.otherScreenBrandTagline.tr(),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                LocaleKeys.otherScreenBrandSubtitle.tr(),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.surface.withValues(alpha: 0.6),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),

              // * Settings Grid
              GridView.count(
                crossAxisCount: 3,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 0.95,
                children: [
                  OtherCard(
                    icon: Icons.settings_outlined,
                    text: LocaleKeys.otherScreenSettings.tr(),
                    iconColor: colors.secondary,
                    iconBackgroundColor: colors.secondaryContainer.withValues(
                      alpha: 0.5,
                    ),
                    onTap: () => context.pushToSetting(),
                  ),
                  OtherCard(
                    icon: Icons.account_balance_wallet_outlined,
                    text: LocaleKeys.otherScreenManageAssets.tr(),
                    iconColor: colors.secondary,
                    iconBackgroundColor: colors.secondaryContainer.withValues(
                      alpha: 0.5,
                    ),
                    onTap: () => context.goToAsset(),
                  ),
                  OtherCard(
                    icon: Icons.category_outlined,
                    text: LocaleKeys.otherScreenManageCategories.tr(),
                    iconColor: colors.secondary,
                    iconBackgroundColor: colors.secondaryContainer.withValues(
                      alpha: 0.5,
                    ),
                    onTap: () => context.pushToCategory(),
                  ),
                  // * Pintu masuk BudgetScreen (F8); label & ikon fitur budget
                  OtherCard(
                    icon: Icons.attach_money_outlined,
                    text: LocaleKeys.budgetScreenTitle.tr(),
                    iconColor: colors.secondary,
                    iconBackgroundColor: colors.secondaryContainer.withValues(
                      alpha: 0.5,
                    ),
                    onTap: () => context.pushToBudget(),
                  ),
                  OtherCard(
                    icon: Icons.lock_outline,
                    text: LocaleKeys.otherScreenPassword.tr(),
                    iconColor: colors.secondary,
                    iconBackgroundColor: colors.secondaryContainer.withValues(
                      alpha: 0.5,
                    ),
                    onTap: () => context.pushToSecurity(),
                  ),
                  OtherCard(
                    icon: Icons.cloud_upload_outlined,
                    text: LocaleKeys.otherScreenBackup.tr(),
                    iconColor: colors.secondary,
                    iconBackgroundColor: colors.secondaryContainer.withValues(
                      alpha: 0.5,
                    ),
                    onTap: () => context.pushToBackup(),
                  ),
                  OtherCard(
                    icon: Icons.repeat_outlined,
                    text: LocaleKeys.otherScreenAutoTransaction.tr(),
                    iconColor: colors.secondary,
                    iconBackgroundColor: colors.secondaryContainer.withValues(
                      alpha: 0.5,
                    ),
                    onTap: () => context.pushToAutoTransaction(),
                  ),
                  OtherCard(
                    icon: Icons.table_chart_outlined,
                    text: LocaleKeys.otherScreenExport.tr(),
                    iconColor: colors.secondary,
                    iconBackgroundColor: colors.secondaryContainer.withValues(
                      alpha: 0.5,
                    ),
                    onTap: () => context.pushToExport(),
                  ),
                  OtherCard(
                    icon: Icons.fact_check_outlined,
                    text: LocaleKeys.dataCheckTitle.tr(),
                    iconColor: colors.secondary,
                    iconBackgroundColor: colors.secondaryContainer.withValues(
                      alpha: 0.5,
                    ),
                    onTap: () => context.pushToDataCheck(),
                  ),
                  OtherCard(
                    icon: Icons.help_outline,
                    text: LocaleKeys.otherScreenHelp.tr(),
                    iconColor: colors.secondary,
                    iconBackgroundColor: colors.secondaryContainer.withValues(
                      alpha: 0.5,
                    ),
                    onTap: () => _showComingSoon(context),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
