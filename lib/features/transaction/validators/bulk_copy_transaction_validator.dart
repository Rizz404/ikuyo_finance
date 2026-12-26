import 'package:easy_localization/easy_localization.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_input.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';

class BulkCopyTransactionValidator {
  const BulkCopyTransactionValidator._();

  static String? amount(String? value, [Currency? currency]) {
    if (value == null || value.isEmpty) {
      return LocaleKeys.transactionBulkCopyAmountRequired.tr();
    }
    final amount = CurrencyInput.parse(
      value,
      currency ?? CurrencyInput.defaultCurrency,
    );
    if (amount == null || amount <= 0) {
      return LocaleKeys.transactionBulkCopyAmountMustBePositive.tr();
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
    if (value == null || value.isEmpty) {
      return LocaleKeys.transactionBulkCopyAssetRequired.tr();
    }
    return null;
  }

  static String? categoryUlid(String? value) {
    // * Category is optional
    return null;
  }

  static String? transactionDate(DateTime? value) {
    // * Date is optional
    return null;
  }

  static String? description(String? value) {
    if (value != null && value.length > 500) {
      return LocaleKeys.transactionValidatorDescriptionMaxLength.tr();
    }
    return null;
  }
}
