import 'package:easy_localization/easy_localization.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_input.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';

class UpdateTransactionValidator {
  const UpdateTransactionValidator._();

  static String? ulid(String? value) {
    if (value == null || value.isEmpty) {
      return LocaleKeys.transactionValidatorUlidRequired.tr();
    }
    return null;
  }

  static String? amount(String? value, [Currency? currency]) {
    if (value == null || value.isEmpty) {
      return LocaleKeys.transactionValidatorAmountRequired.tr();
    }
    final amount = CurrencyInput.parse(
      value,
      currency ?? CurrencyInput.defaultCurrency,
    );
    if (amount == null || amount <= 0) {
      return LocaleKeys.transactionValidatorAmountPositive.tr();
    }
    if (CurrencyInput.isTooLarge(
      amount,
      currency ?? CurrencyInput.defaultCurrency,
    )) {
      return LocaleKeys.autoTransactionValidatorAmountTooLarge.tr();
    }
    return null;
  }

  static String? assetUlid(String? value) {
    // * Optional for update
    return null;
  }

  static String? categoryUlid(String? value) {
    // * Optional for update
    return null;
  }

  static String? transactionDate(DateTime? value) {
    // * Optional for update
    return null;
  }

  static String? description(String? value) {
    if (value != null && value.length > 500) {
      return LocaleKeys.transactionValidatorDescriptionMaxLength.tr();
    }
    return null;
  }

  static String? imagePath(String? value) {
    // * Optional for update
    return null;
  }
}
