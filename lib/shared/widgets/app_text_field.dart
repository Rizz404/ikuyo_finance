import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:ikuyo_finance/core/currency/cubit/currency_cubit.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_input.dart';
import 'package:ikuyo_finance/core/extensions/theme_extension.dart';

enum AppTextFieldType {
  email,
  password,
  text,
  phone,
  number,
  currency,
  url,
  multiline,
  hidden, // * Hidden field untuk form validation tanpa UI visible
}

class AppTextField extends StatefulWidget {
  final String name;
  final String? initialValue;

  /// Mata uang nominal yang diketik; null berarti mata uang utama
  final CurrencyCode? currency;

  /// Terima minus di depan nominal, mis. saldo kartu kredit
  final bool allowNegative;
  final String label;
  final String? placeHolder;
  final AppTextFieldType type;
  final int? maxLines;
  final String? Function(String?)? validator;
  final bool enableAutoCapitalization;
  final bool readOnly;
  final String? prefixText;
  final String? suffixText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final void Function(String?)? onChanged;
  final bool? enabled;

  const AppTextField({
    super.key,
    required this.name,
    this.initialValue,
    this.currency,
    this.allowNegative = false,
    required this.label,
    this.placeHolder,
    this.type = AppTextFieldType.text,
    this.maxLines,
    this.validator,
    this.enableAutoCapitalization = true,
    this.readOnly = false,
    this.prefixText,
    this.suffixText,
    this.prefixIcon,
    this.suffixIcon,
    this.onChanged,
    this.enabled,
  });

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _obscureText = true;

  Currency _currency(BuildContext context) => Currency.getByCode(
    widget.currency ?? context.read<CurrencyCubit>().state.currentCurrency,
  );

  @override
  Widget build(BuildContext context) {
    final isPassword = widget.type == AppTextFieldType.password;
    final isHidden = widget.type == AppTextFieldType.hidden;
    final isMultiline =
        widget.type == AppTextFieldType.multiline ||
        (widget.maxLines != null && widget.maxLines! > 1);

    // * Return invisible field untuk hidden type
    if (isHidden) {
      return SizedBox(
        height: 0,
        child: FormBuilderTextField(
          name: widget.name,
          initialValue: widget.initialValue,
          validator: widget.validator,
          onChanged: widget.onChanged,
          style: const TextStyle(height: 0, fontSize: 0),
          decoration: const InputDecoration(
            border: InputBorder.none,
            contentPadding: EdgeInsets.zero,
            constraints: BoxConstraints(maxHeight: 0, maxWidth: 0),
          ),
        ),
      );
    }

    // Menentukan keyboard type berdasarkan enum
    TextInputType getKeyboardType() {
      switch (widget.type) {
        case AppTextFieldType.email:
          return TextInputType.emailAddress;
        case AppTextFieldType.phone:
          return TextInputType.phone;
        case AppTextFieldType.number:
          return TextInputType.number;
        case AppTextFieldType.currency:
          // * Mata uang berdesimal butuh tombol desimal (iOS number pad)
          final currency = _currency(context);
          return TextInputType.numberWithOptions(
            signed: widget.allowNegative,
            decimal: currency.decimalDigits > 0,
          );
        case AppTextFieldType.url:
          return TextInputType.url;
        case AppTextFieldType.multiline:
          return TextInputType.multiline;
        default:
          return TextInputType.text;
      }
    }

    // Menentukan text capitalization
    TextCapitalization getTextCapitalization() {
      if (!widget.enableAutoCapitalization) return TextCapitalization.none;

      switch (widget.type) {
        case AppTextFieldType.email:
        case AppTextFieldType.password:
        case AppTextFieldType.phone:
        case AppTextFieldType.number:
        case AppTextFieldType.currency:
        case AppTextFieldType.url:
          return TextCapitalization.none;
        default:
          return TextCapitalization.sentences;
      }
    }

    // Menentukan input formatters
    List<TextInputFormatter> getInputFormatters() {
      switch (widget.type) {
        case AppTextFieldType.number:
          return [FilteringTextInputFormatter.digitsOnly];
        case AppTextFieldType.currency:
          return [
            _CurrencyFormatter(
              _currency(context),
              allowNegative: widget.allowNegative,
            ),
          ];
        case AppTextFieldType.phone:
          return [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-\s\(\)]'))];
        default:
          return [];
      }
    }

    // Menentukan prefix dan suffix text
    String? getPrefixText() {
      if (widget.prefixText != null) return widget.prefixText;

      switch (widget.type) {
        case AppTextFieldType.currency:
          final currency = _currency(context);
          return currency.symbol;
        default:
          return null;
      }
    }

    // * Format initial value untuk currency field
    String? formattedInitialValue = widget.initialValue;
    if (widget.type == AppTextFieldType.currency &&
        widget.initialValue != null) {
      final currency = _currency(context);
      formattedInitialValue = _CurrencyFormatter.formatValue(
        widget.initialValue!,
        currency,
      );
    }

    return FormBuilderTextField(
      name: widget.name,
      initialValue: formattedInitialValue,
      maxLines: isPassword ? 1 : (widget.maxLines ?? (isMultiline ? 5 : 1)),
      obscureText: isPassword ? _obscureText : false,
      keyboardType: getKeyboardType(),
      textCapitalization: getTextCapitalization(),
      inputFormatters: getInputFormatters(),
      readOnly: widget.readOnly,
      valueTransformer: (value) => value?.trim(),
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.placeHolder,
        prefixText: getPrefixText(),
        suffixText: widget.suffixText,
        prefixIcon: widget.prefixIcon,
        suffixIcon:
            widget.suffixIcon ??
            (isPassword
                ? IconButton(
                    icon: Icon(
                      _obscureText ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscureText = !_obscureText;
                      });
                    },
                  )
                : null),
        filled: true,
        fillColor: context.colors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: context.colors.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: context.colors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: context.colors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: context.semantic.error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: context.semantic.error, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
      validator: widget.validator,
      // * Error hilang segera setelah field diperbaiki (setelah submit gagal)
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      enabled: widget.enabled ?? true,
    );
  }
}

/// Dynamic currency formatter based on Currency model
/// Supports different thousand/decimal separators per currency
class _CurrencyFormatter extends TextInputFormatter {
  final Currency currency;
  final bool allowNegative;

  const _CurrencyFormatter(this.currency, {this.allowNegative = false});

  /// Static method to format initial value
  /// * Caller mengirim angka kanonik (mis. `toStringAsFixed`, desimal '.'),
  /// * jadi bagian desimal wajib dipertahankan (A08: 12.50 -> 1,250).
  static String formatValue(String value, Currency currency) {
    if (value.isEmpty) return value;

    final canonical = double.tryParse(value.trim());
    if (canonical != null && canonical.isFinite) {
      return CurrencyInput.formatAmount(canonical, currency);
    }

    final cleanDigits = value.replaceAll(RegExp(r'[^\d]'), '');
    if (cleanDigits.isEmpty) return '';

    return _addThousandSeparator(cleanDigits, currency.thousandSeparator);
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;

    final (start, end) = _insertedRange(oldValue, newValue);
    final inserted = newValue.text.substring(start, end);
    final before = _plain(newValue.text.substring(0, start));
    final after = _plain(newValue.text.substring(end));
    final hasDecimal = '$before$after'.contains('.');

    if (inserted.length <= 1) {
      final typed = switch (inserted) {
        // * Pemisah yang baru diketik selalu berarti desimal
        '.' || ',' when currency.decimalDigits > 0 && !hasDecimal => '.',
        '-' when before.isEmpty && !after.contains('-') => '-',
        _ when RegExp(r'^\d$').hasMatch(inserted) => inserted,
        _ => '',
      };
      return _format('$before$typed$after', before.length + typed.length);
    }
    if (RegExp(r'^\d+$').hasMatch(inserted)) {
      return _format('$before$inserted$after', before.length + inserted.length);
    }

    // * Tempelan: baca isi kolom seutuhnya, lalu potongannya saja
    final whole = CurrencyInput.readPasted(newValue.text, currency);
    if (whole != null) return _format(whole, whole.length - after.length);
    final part = CurrencyInput.readPasted(inserted, currency);
    if (part == null || hasDecimal && part.contains('.')) return oldValue;
    return _format('$before$part$after', before.length + part.length);
  }

  /// Bagian teks baru yang diketik atau ditempel; kosong berarti menghapus
  static (int, int) _insertedRange(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final old = oldValue.text;
    final text = newValue.text;

    // * Seleksi lama membedakan "ganti semua" dari "hapus satu huruf"
    final selection = oldValue.selection;
    if (selection.isValid) {
      final tail = old.length - selection.end;
      if (text.length >= selection.start + tail &&
          text.startsWith(old.substring(0, selection.start)) &&
          text.endsWith(old.substring(selection.end))) {
        return (selection.start, text.length - tail);
      }
    }

    final cursor = newValue.selection.isValid
        ? newValue.selection.end
        : text.length;
    final after = text.substring(cursor);
    if (!old.endsWith(after)) return (0, text.length);
    final limit = min(cursor, old.length - after.length);
    var start = 0;
    while (start < limit && old[start] == text[start]) {
      start++;
    }
    return (start, cursor);
  }

  /// Teks kolom menjadi angka polos berdesimal '.'
  String _plain(String text) {
    final kept = text.replaceAll(currency.thousandSeparator, '');
    return kept
        .replaceAll(currency.decimalSeparator, '.')
        .replaceAll(
          RegExp(currency.decimalDigits > 0 ? r'[^\d.-]' : r'[^\d-]'),
          '',
        );
  }

  /// Susun ulang angka polos dengan pemisah; [cursor] adalah posisi di [plain]
  TextEditingValue _format(String plain, int cursor) {
    final sign = allowNegative && plain.contains('-') ? '-' : '';
    final head = plain.substring(0, max(cursor, 0));
    var position = head.replaceAll('-', '').length;
    if (sign.isNotEmpty && head.isNotEmpty) position++;

    final parts = plain.replaceAll('-', '').split('.');
    var whole = parts[0];
    var fraction = '';
    if (parts.length > 1) {
      if (whole.isEmpty) {
        whole = '0';
        if (head.contains('.')) position++;
      }
      final digits = parts.sublist(1).join();
      fraction =
          currency.decimalSeparator +
          digits.substring(0, min(digits.length, currency.decimalDigits));
    }
    final text =
        '$sign${_addThousandSeparator(whole, currency.thousandSeparator)}'
        '$fraction';

    var offset = 0;
    for (var passed = 0; offset < text.length && passed < position; offset++) {
      if (text[offset] != currency.thousandSeparator) passed++;
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }

  /// Add thousand separators to a digit-only string
  static String _addThousandSeparator(String value, String separator) {
    if (value.length <= 3) return value;

    String result = '';
    int count = 0;

    for (int i = value.length - 1; i >= 0; i--) {
      if (count > 0 && count % 3 == 0) {
        result = '$separator$result';
      }
      result = value[i] + result;
      count++;
    }

    return result;
  }
}
