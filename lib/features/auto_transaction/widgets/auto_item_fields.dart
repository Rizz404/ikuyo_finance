import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/features/asset/bloc/asset_bloc.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_item_template.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/category/bloc/category_bloc.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/bloc/transaction_bloc.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/validators/create_transaction_validator.dart';
import 'package:ikuyo_finance/shared/widgets/app_searchable_dropdown.dart';
import 'package:ikuyo_finance/shared/widgets/app_text.dart';
import 'package:ikuyo_finance/shared/widgets/app_text_field.dart';

/// Isian sebuah item otomatis, di dalam [FormBuilder] milik layar
class AutoItemFields extends StatefulWidget {
  final AutoTransactionItem? item;

  const AutoItemFields({super.key, this.item});

  @override
  State<AutoItemFields> createState() => AutoItemFieldsState();
}

class AutoItemFieldsState extends State<AutoItemFields> {
  CategoryType _type = CategoryType.expense;
  Asset? _asset;
  Category? _category;
  List<Asset> _assets = [];
  List<Category> _categories = [];
  bool _searchingAssets = false;
  bool _searchingCategories = false;

  // * Dinaikkan saat isian diganti dari luar, supaya dropdown dibuat ulang
  int _revision = 0;

  CurrencyCode get _currency => _asset == null
      ? _originalCurrency ?? context.mainCurrency
      : context.currencyOf(_asset!.currency);

  CurrencyCode? get _originalCurrency => widget.item?.amountMinor == null
      ? null
      : context.currencyOf(widget.item!.asset.target?.currency);

  /// Angka lama tidak boleh dipakai untuk mata uang lain
  bool get _needsNewAmount =>
      _originalCurrency != null && _originalCurrency != _currency;

  void _onAssetChanged(Asset? asset) {
    final before = _currency;
    final amount = FormBuilder.of(context)!.fields['itemAmount'];
    setState(() => _asset = asset);
    final after = _currency;
    if (before == after) return;
    final original = widget.item?.amountMinor;
    amount?.didChange(
      after == _originalCurrency && original != null
          ? CurrencyInput.formatMinor(original, Currency.getByCode(after))
          : '',
    );
  }

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    if (item != null) {
      final type = item.type;
      if (type != null) _type = CategoryType.values[type];
      _asset = _liveAsset(item.asset.target);
      _category = _liveCategory(item.category.target, _type);
    }
    context.read<TransactionBloc>().add(
      TransactionFetched(startDate: DateTime(2000), endDate: DateTime(2099)),
    );
    _searchAssets('');
    _searchCategories('');
  }

  static Asset? _liveAsset(Asset? asset) =>
      asset?.deletedAt == null ? asset : null;

  static Category? _liveCategory(Category? category, CategoryType type) =>
      category?.deletedAt == null && category?.categoryType == type
      ? category
      : null;

  Future<void> _searchAssets(String query) async {
    setState(() => _searchingAssets = true);
    try {
      final assets = await context.read<AssetBloc>().searchAssetsForDropdown(
        query: query.isEmpty ? null : query,
      );
      if (mounted) setState(() => _assets = assets);
    } finally {
      if (mounted) setState(() => _searchingAssets = false);
    }
  }

  Future<void> _searchCategories(String query) async {
    setState(() => _searchingCategories = true);
    try {
      final categories = await context
          .read<CategoryBloc>()
          .searchCategoriesForDropdown(
            query: query.isEmpty ? null : query,
            type: _type,
          );
      if (mounted) setState(() => _categories = categories);
    } finally {
      if (mounted) setState(() => _searchingCategories = false);
    }
  }

  /// Isi formulir; panggil setelah `saveAndValidate` berhasil
  AutoItemTemplate template(Map<String, dynamic> values) {
    final description = values['itemDescription'] as String?;
    return AutoItemTemplate(
      assetUlid: values['itemAssetUlid'] as String,
      categoryUlid: values['itemCategoryUlid'] as String?,
      type: _type,
      amountMinor: amountToMinor(
        CurrencyInput.parse(
          values['itemAmount'] as String?,
          Currency.getByCode(_currency),
        )!,
        CurrencyBook.digits(_currency),
      ),
      currency: _currency,
      description: description == null || description.isEmpty
          ? null
          : description,
    );
  }

  void _setType(CategoryType type) {
    FormBuilder.of(context)!.fields['itemCategoryUlid']?.didChange(null);
    setState(() {
      _type = type;
      _category = null;
      _revision++;
    });
    _searchCategories('');
  }

  void _copyFrom(Transaction? source) {
    if (source == null) return;
    final form = FormBuilder.of(context)!;
    final type = source.direction;
    final sourceCurrency = context.currencyOf(source.asset.target?.currency);
    final asset = _liveAsset(source.asset.target);
    final category = _liveCategory(source.category.target, type);

    // * Aset sumber sudah tidak ada: nominal hanya disalin kalau mata uangnya
    // * sama dengan aset yang dipilih
    final target = asset == null ? _currency : sourceCurrency;
    form.fields['itemAmount']?.didChange(
      target == sourceCurrency
          ? CurrencyInput.formatAmount(
              context.amountOf(source.amountMinor, sourceCurrency),
              Currency.getByCode(sourceCurrency),
            )
          : '',
    );
    form.fields['itemDescription']?.didChange(source.description ?? '');
    if (asset != null) form.fields['itemAssetUlid']?.didChange(asset.ulid);
    form.fields['itemCategoryUlid']?.didChange(category?.ulid);
    setState(() {
      _type = type;
      _asset = asset ?? _asset;
      _category = category;
      _revision++;
    });
    _searchCategories('');
  }

  String? _initialAmount() {
    final minor = widget.item?.amountMinor;
    if (minor == null) return null;
    final currency = _originalCurrency ?? context.mainCurrency;
    return context
        .amountOf(minor, currency)
        .toStringAsFixed(CurrencyBook.digits(currency));
  }

  String? _validateAmount(String? value) {
    final currency = Currency.getByCode(_currency);
    final error = CreateTransactionValidator.amount(value, currency);
    if (error != null) return error;
    // * Di atas batas server; konversinya sendiri bisa melempar galat
    final minor =
        CurrencyInput.parse(value, currency)! * pow(10, currency.decimalDigits);
    return minor > maxAmountMinor
        ? LocaleKeys.autoTransactionValidatorAmountTooLarge.tr()
        : null;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BlocBuilder<TransactionBloc, TransactionState>(
          builder: (context, state) => AppSearchableDropdown<Transaction>(
            name: 'sourceTransaction',
            label: LocaleKeys.autoTransactionItemUpsertTransactionLabel.tr(),
            hintText: LocaleKeys.autoTransactionItemUpsertTransactionHint.tr(),
            items: state.transactions,
            isLoading: state.status == TransactionStatus.loading,
            isLoadingMore: state.status == TransactionStatus.loadingMore,
            hasMore: !state.hasReachedMax,
            onSearch: (query) => context.read<TransactionBloc>().add(
              TransactionSearched(query: query),
            ),
            onLoadMore: () => context.read<TransactionBloc>().add(
              const TransactionFetchedMore(),
            ),
            onChanged: _copyFrom,
            itemDisplayMapper: (tx) =>
                tx.description ?? LocaleKeys.dataCheckUnnamed.tr(),
            itemValueMapper: (tx) => tx.ulid,
            itemSubtitleMapper: (tx) {
              final date = tx.transactionDate;
              final parts = [
                tx.category.target?.name,
                if (date != null)
                  DateFormat.yMMMd(context.locale.toString()).format(date),
              ].nonNulls.toList();
              return parts.isEmpty ? null : parts.join(' · ');
            },
            prefixIcon: const Icon(Icons.copy_outlined),
          ),
        ),
        const SizedBox(height: 16),
        SegmentedButton<CategoryType>(
          segments: [
            ButtonSegment(
              value: CategoryType.expense,
              label: Text(LocaleKeys.transactionUpsertTypeExpense.tr()),
            ),
            ButtonSegment(
              value: CategoryType.income,
              label: Text(LocaleKeys.transactionUpsertTypeIncome.tr()),
            ),
          ],
          selected: {_type},
          onSelectionChanged: (selected) => _setType(selected.single),
        ),
        const SizedBox(height: 16),
        AppTextField(
          key: ValueKey('itemAmount_${_currency.name}_$_revision'),
          name: 'itemAmount',
          label: LocaleKeys.transactionUpsertAmountLabel.tr(),
          type: AppTextFieldType.currency,
          currency: _currency,
          initialValue: _needsNewAmount ? null : _initialAmount(),
          validator: _validateAmount,
        ),
        if (_needsNewAmount) ...[
          const SizedBox(height: 4),
          AppText(
            LocaleKeys.currencyNewAmountNeeded.tr(
              namedArgs: {
                'from': _originalCurrency!.name.toUpperCase(),
                'to': _currency.name.toUpperCase(),
              },
            ),
            style: AppTextStyle.bodySmall,
          ),
        ],
        const SizedBox(height: 16),
        AppSearchableDropdown<Asset>(
          key: ValueKey('asset_$_revision'),
          name: 'itemAssetUlid',
          label: LocaleKeys.transactionUpsertAssetLabel.tr(),
          hintText: LocaleKeys.transactionUpsertAssetHint.tr(),
          initialValue: _asset,
          items: _assets,
          isLoading: _searchingAssets,
          onSearch: _searchAssets,
          onChanged: _onAssetChanged,
          itemSubtitleMapper: (asset) =>
              context.currencyOf(asset.currency).name.toUpperCase(),
          itemDisplayMapper: (asset) => asset.name,
          itemValueMapper: (asset) => asset.ulid,
          validator: CreateTransactionValidator.assetUlid,
          prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
        ),
        const SizedBox(height: 16),
        AppSearchableDropdown<Category>(
          key: ValueKey('category_$_revision'),
          name: 'itemCategoryUlid',
          label: LocaleKeys.transactionUpsertCategoryLabel.tr(),
          hintText: LocaleKeys.transactionUpsertCategoryHint.tr(),
          initialValue: _category,
          items: _categories,
          isLoading: _searchingCategories,
          onSearch: _searchCategories,
          onChanged: (category) => _category = category,
          itemDisplayMapper: (category) => category.name,
          itemValueMapper: (category) => category.ulid,
          prefixIcon: const Icon(Icons.category_outlined),
        ),
        const SizedBox(height: 16),
        AppTextField(
          name: 'itemDescription',
          label: LocaleKeys.transactionUpsertDescriptionLabel.tr(),
          type: AppTextFieldType.multiline,
          maxLines: 2,
          initialValue: widget.item?.description,
          validator: (value) => value == widget.item?.description
              ? null
              : CreateTransactionValidator.description(value),
        ),
      ],
    );
  }
}
