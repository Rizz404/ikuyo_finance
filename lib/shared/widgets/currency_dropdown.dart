import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/shared/widgets/app_dropdown.dart';

class CurrencyDropdown extends StatelessWidget {
  final CurrencyCode value;
  final bool enabled;
  final ValueChanged<CurrencyCode> onChanged;

  const CurrencyDropdown({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) => AppDropdown<CurrencyCode>(
    name: 'currency',
    label: LocaleKeys.currencyLabel.tr(),
    initialValue: value,
    enabled: enabled,
    prefixIcon: const Icon(Icons.payments_outlined),
    onChanged: (code) {
      if (code != null) onChanged(code);
    },
    items: [
      for (final c in Currency.currencies.values)
        AppDropdownItem(
          value: c.code,
          label: '${c.code.name.toUpperCase()} (${c.symbol})',
          icon: const SizedBox.shrink(),
        ),
    ],
  );
}
