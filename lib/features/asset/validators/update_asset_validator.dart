import 'package:easy_localization/easy_localization.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_input.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';

class UpdateAssetValidator {
  const UpdateAssetValidator._();

  static String? ulid(String? value) {
    if (value == null || value.isEmpty) {
      return LocaleKeys.assetValidatorUlidRequired.tr();
    }
    return null;
  }

  static String? name(String? value) {
    if (value == null || value.isEmpty) {
      return null; // * Optional for update
    }
    if (value.length < 2) {
      return LocaleKeys.assetValidatorNameMinLength.tr();
    }
    if (value.length > 50) {
      return LocaleKeys.assetValidatorNameMaxLength.tr();
    }
    return null;
  }

  static String? type(dynamic value) {
    // * Optional for update
    return null;
  }

  // * Saldo boleh negatif, mis. kartu kredit
  static String? balance(String? value, [Currency? currency]) {
    if (value == null || value.isEmpty) {
      return LocaleKeys.assetValidatorBalanceRequired.tr();
    }
    final parsed = CurrencyInput.parse(
      value,
      currency ?? CurrencyInput.defaultCurrency,
    );
    if (parsed == null) {
      return LocaleKeys.assetValidatorBalanceInvalid.tr();
    }
    if (CurrencyInput.isTooLarge(
      parsed,
      currency ?? CurrencyInput.defaultCurrency,
    )) {
      return LocaleKeys.autoTransactionValidatorAmountTooLarge.tr();
    }
    return null;
  }

  static String? icon(String? value) {
    // * Optional for update
    return null;
  }
}
