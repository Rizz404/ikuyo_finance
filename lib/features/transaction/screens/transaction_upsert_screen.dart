import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:go_router/go_router.dart';
import 'package:ikuyo_finance/core/extensions/currency_extension.dart';
import 'package:ikuyo_finance/core/currency/cubit/currency_cubit.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_input.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/core/extensions/navigator_extension.dart';
import 'package:ikuyo_finance/core/extensions/theme_extension.dart';
import 'package:ikuyo_finance/core/utils/toast_helper.dart';
import 'package:ikuyo_finance/features/asset/bloc/asset_bloc.dart';
import 'package:ikuyo_finance/features/category/bloc/category_bloc.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/bloc/transaction_bloc.dart';
import 'package:ikuyo_finance/features/transaction/models/create_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/models/update_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/validators/create_transaction_validator.dart';
import 'package:ikuyo_finance/features/transaction/validators/update_transaction_validator.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/shared/widgets/app_button.dart';
import 'package:ikuyo_finance/shared/widgets/app_date_time_picker.dart';
import 'package:ikuyo_finance/shared/widgets/app_searchable_dropdown.dart';
import 'package:ikuyo_finance/shared/widgets/app_text.dart';
import 'package:ikuyo_finance/shared/widgets/app_text_field.dart';
import 'package:ikuyo_finance/shared/widgets/screen_wrapper.dart';

class TransactionUpsertScreen extends StatefulWidget {
  final Transaction? transaction;
  final bool isCopy;

  const TransactionUpsertScreen({
    super.key,
    this.transaction,
    this.isCopy = false,
  });

  bool get isEdit => transaction != null && !isCopy;

  bool get hasSourceTransaction => transaction != null;

  @override
  State<TransactionUpsertScreen> createState() =>
      _TransactionUpsertScreenState();
}

class _TransactionUpsertScreenState extends State<TransactionUpsertScreen> {
  final _formKey = GlobalKey<FormBuilderState>();
  CategoryType _selectedType = CategoryType.expense;
  Category? _selectedCategory;

  List<Asset> _assets = [];
  bool _isSearchingAssets = false;

  List<Category> _categories = [];
  bool _isSearchingCategories = false;

  @override
  void initState() {
    super.initState();
    if (widget.hasSourceTransaction) {
      final category = widget.transaction!.category.target;
      _selectedType = widget.transaction!.direction;
      // * Kategori lama yang jenisnya beda tidak akan disimpan, jadi jangan
      // * ditampilkan seolah terpilih
      if (category != null && category.categoryType == _selectedType) {
        _selectedCategory = category;
      }
    }

    _searchAssets('');
    _searchCategories('');
  }

  // * Search assets using bloc method
  Future<void> _searchAssets(String query) async {
    setState(() => _isSearchingAssets = true);
    try {
      final bloc = context.read<AssetBloc>();
      final assets = await bloc.searchAssetsForDropdown(
        query: query.isEmpty ? null : query,
      );

      if (mounted) {
        setState(() => _assets = assets);
      }
    } finally {
      if (mounted) {
        setState(() => _isSearchingAssets = false);
      }
    }
  }

  // * Search categories using bloc method (filtered by type)
  Future<void> _searchCategories(String query, [CategoryType? type]) async {
    setState(() => _isSearchingCategories = true);
    try {
      final bloc = context.read<CategoryBloc>();
      final categories = await bloc.searchCategoriesForDropdown(
        query: query.isEmpty ? null : query,
        type: type ?? _selectedType,
      );

      if (mounted) {
        setState(() => _categories = categories);
      }
    } finally {
      if (mounted) {
        setState(() => _isSearchingCategories = false);
      }
    }
  }

  void _handleWriteStatus(BuildContext context, TransactionState state) {
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final action = state.writeAction;
    if (action != TransactionWriteAction.create &&
        action != TransactionWriteAction.update &&
        action != TransactionWriteAction.delete) {
      return;
    }

    if (state.writeStatus == TransactionWriteStatus.success) {
      ToastHelper.instance.showSuccess(
        context: context,
        title:
            state.writeSuccessMessage ??
            LocaleKeys.transactionUpsertSuccess.tr(),
      );
      context.read<TransactionBloc>().add(const TransactionWriteStatusReset());
      if (widget.isCopy) {
        context.goToTransaction();
      } else {
        context.pop(true);
      }
    } else if (state.writeStatus == TransactionWriteStatus.failure) {
      ToastHelper.instance.showError(
        context: context,
        title:
            state.writeErrorMessage ??
            LocaleKeys.transactionUpsertErrorOccurred.tr(),
      );
      context.read<TransactionBloc>().add(const TransactionWriteStatusReset());
    }
  }

  void _onSubmit() {
    if (_formKey.currentState?.saveAndValidate() ?? false) {
      final values = _formKey.currentState!.value;
      final currency = context.read<CurrencyCubit>().state.currency;
      final amountRaw = values['amount'] as String?;
      final amount = CurrencyInput.parse(amountRaw, currency) ?? 0;

      // * Kategori lama yang tidak cocok dengan arah terpilih tidak dikirim
      var categoryUlid = values['categoryUlid'] as String?;
      final originalCategory = widget.transaction?.category.target;
      if (originalCategory != null &&
          categoryUlid == originalCategory.ulid &&
          originalCategory.categoryType != _selectedType) {
        categoryUlid = null;
      }

      if (widget.isEdit) {
        context.read<TransactionBloc>().add(
          TransactionUpdated(
            params: UpdateTransactionParams(
              ulid: widget.transaction!.ulid,
              assetUlid: values['assetUlid'] as String?,
              categoryUlid: categoryUlid,
              type: _selectedType,
              amount: amount,
              transactionDate: values['transactionDate'] as DateTime?,
              description: values['description'] as String?,
            ),
          ),
        );
      } else {
        context.read<TransactionBloc>().add(
          TransactionCreated(
            params: CreateTransactionParams(
              assetUlid: values['assetUlid'] as String,
              categoryUlid: categoryUlid,
              type: _selectedType,
              amount: amount,
              transactionDate: values['transactionDate'] as DateTime?,
              description: values['description'] as String?,
            ),
          ),
        );
      }
    }
  }

  void _onCopyTransaction() {
    final transaction = widget.transaction;
    if (transaction == null) return;

    context.pushToAddTransaction(sourceTransaction: transaction);
  }

  String? _buildInitialAmountValue() {
    final minor = widget.transaction?.amountMinor;
    if (minor == null) return null;
    final amount = context.amountOf(minor);

    final decimalDigits = context
        .read<CurrencyCubit>()
        .state
        .currency
        .decimalDigits;
    return amount.toStringAsFixed(decimalDigits);
  }

  void _onDelete() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: AppText(
          LocaleKeys.transactionUpsertDeleteTitle.tr(),
          style: AppTextStyle.titleMedium,
          fontWeight: FontWeight.bold,
        ),
        content: AppText(
          LocaleKeys.transactionUpsertDeleteConfirm.tr(),
          style: AppTextStyle.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: AppText(
              LocaleKeys.transactionUpsertCancel.tr(),
              color: context.colorScheme.outline,
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.read<TransactionBloc>().add(
                TransactionDeleted(ulid: widget.transaction!.ulid),
              );
            },
            child: AppText(
              LocaleKeys.transactionUpsertDelete.tr(),
              color: context.semantic.error,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  IconData _getAssetIcon(AssetType type) {
    switch (type) {
      case AssetType.cash:
        return Icons.money;
      case AssetType.bank:
        return Icons.account_balance;
      case AssetType.eWallet:
        return Icons.phone_android;
      case AssetType.stock:
        return Icons.trending_up;
      case AssetType.crypto:
        return Icons.connecting_airports_outlined;
    }
  }

  Color _getCategoryColor(Category category, BuildContext context) {
    if (category.color != null) {
      try {
        return Color(int.parse(category.color!.replaceFirst('#', '0xFF')));
      } catch (_) {}
    }
    return category.categoryType == CategoryType.expense
        ? context.semantic.error
        : context.semantic.success;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<TransactionBloc, TransactionState>(
      listenWhen: (prev, curr) => prev.writeStatus != curr.writeStatus,
      listener: _handleWriteStatus,
      child: Scaffold(
        appBar: AppBar(
          title: AppText(
            widget.isCopy
                ? LocaleKeys.transactionUpsertCopyTitle.tr()
                : widget.isEdit
                ? LocaleKeys.transactionUpsertEditTitle.tr()
                : LocaleKeys.transactionUpsertAddTitle.tr(),
            style: AppTextStyle.titleLarge,
            fontWeight: FontWeight.bold,
          ),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.pop(),
          ),
        ),
        body: ScreenWrapper(child: _buildForm()),
      ),
    );
  }

  Widget _buildForm() {
    return FormBuilder(
      key: _formKey,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TransactionTypeSelector(
              selectedType: _selectedType,
              onTypeChanged: (type) {
                final originalCategory = widget.transaction?.category.target;
                final originalType = originalCategory?.categoryType;
                // * FormBuilder memulihkan nilai lama saat dropdown kategori
                // * dibuat ulang; kosongkan dulu agar tidak tersimpan diam-diam
                if (type != _selectedType) {
                  _formKey.currentState?.fields['categoryUlid']?.didChange(
                    null,
                  );
                }
                setState(() {
                  _selectedType = type;
                  // * Restore original category if reverting to original type,
                  // * otherwise clear it since categories differ per type
                  if (originalType != null && type == originalType) {
                    _selectedCategory = originalCategory;
                  } else {
                    _selectedCategory = null;
                  }
                });
                _searchCategories('', type);
              },
            ),
            const SizedBox(height: 24),

            // * Amount Field - use currency type for proper formatting
            AppTextField(
              name: 'amount',
              label: LocaleKeys.transactionUpsertAmountLabel.tr(),
              type: AppTextFieldType.currency,
              initialValue: _buildInitialAmountValue(),
              validator: (value) {
                final currency = context.read<CurrencyCubit>().state.currency;
                return widget.isEdit
                    ? UpdateTransactionValidator.amount(value, currency)
                    : CreateTransactionValidator.amount(value, currency);
              },
            ),
            const SizedBox(height: 16),

            // * Asset Searchable Dropdown
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: AppSearchableDropdown<Asset>(
                    name: 'assetUlid',
                    label: LocaleKeys.transactionUpsertAssetLabel.tr(),
                    hintText: LocaleKeys.transactionUpsertAssetHint.tr(),
                    initialValue: widget.transaction?.asset.target,
                    prefixIcon: const Icon(
                      Icons.account_balance_wallet_outlined,
                    ),
                    items: _assets,
                    isLoading: _isSearchingAssets,
                    onSearch: _searchAssets,
                    itemDisplayMapper: (asset) => asset.name,
                    itemValueMapper: (asset) => asset.ulid,
                    itemSubtitleMapper: (asset) => asset.assetType.name,
                    itemLeadingMapper: (asset) => Icon(
                      _getAssetIcon(asset.assetType),
                      size: 24,
                      color: context.colorScheme.primary,
                    ),
                    validator: widget.isEdit
                        ? UpdateTransactionValidator.assetUlid
                        : CreateTransactionValidator.assetUlid,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () => context.pushToNewAsset(),
                  icon: const Icon(Icons.add),
                  tooltip: LocaleKeys.transactionUpsertAddAsset.tr(),
                  style: IconButton.styleFrom(
                    backgroundColor: context.colorScheme.primary,
                    foregroundColor: context.colorScheme.onPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // * Category Searchable Dropdown
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: AppSearchableDropdown<Category>(
                    key: ValueKey(
                      'category_${_selectedType}_${_selectedCategory?.ulid}',
                    ),
                    name: 'categoryUlid',
                    label: LocaleKeys.transactionUpsertCategoryLabel.tr(),
                    hintText: LocaleKeys.transactionUpsertCategoryHint.tr(),
                    initialValue: _selectedCategory,
                    prefixIcon: const Icon(Icons.category_outlined),
                    items: _categories,
                    isLoading: _isSearchingCategories,
                    onSearch: _searchCategories,
                    itemDisplayMapper: (category) => category.name,
                    itemValueMapper: (category) => category.ulid,
                    itemSubtitleMapper: (category) =>
                        category.parent.target != null
                        ? '↳ ${LocaleKeys.transactionUpsertSubCategoryOf.tr(namedArgs: {'name': category.parent.target!.name})}'
                        : LocaleKeys.transactionUpsertMainCategory.tr(),
                    itemLeadingMapper: (category) => Icon(
                      category.parent.target != null
                          ? Icons.subdirectory_arrow_right
                          : Icons.folder_outlined,
                      size: 24,
                      color: _getCategoryColor(category, context),
                    ),
                    validator: widget.isEdit
                        ? UpdateTransactionValidator.categoryUlid
                        : CreateTransactionValidator.categoryUlid,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () => context.pushToAddCategory(),
                  icon: const Icon(Icons.add),
                  tooltip: LocaleKeys.transactionUpsertAddCategory.tr(),
                  style: IconButton.styleFrom(
                    backgroundColor: _selectedType == CategoryType.expense
                        ? context.semantic.error
                        : context.semantic.success,
                    foregroundColor: context.colorScheme.onPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // * Date Time Picker
            AppDateTimePicker(
              name: 'transactionDate',
              label: LocaleKeys.transactionUpsertDateTimeLabel.tr(),
              inputType: InputType.both,
              initialValue:
                  widget.transaction?.transactionDate ?? DateTime.now(),
              firstDate: DateTime(2000),
              lastDate: DateTime.now().add(const Duration(days: 365)),
              validator: (value) => widget.isEdit
                  ? UpdateTransactionValidator.transactionDate(value)
                  : CreateTransactionValidator.transactionDate(value),
            ),
            const SizedBox(height: 16),

            // * Description Field
            AppTextField(
              name: 'description',
              label: LocaleKeys.transactionUpsertDescriptionLabel.tr(),
              type: AppTextFieldType.multiline,
              maxLines: 3,
              initialValue: widget.transaction?.description,
              placeHolder: LocaleKeys.transactionUpsertDescriptionPlaceholder
                  .tr(),
              validator: (value) => widget.isEdit
                  ? UpdateTransactionValidator.description(value)
                  : CreateTransactionValidator.description(value),
            ),
            const SizedBox(height: 32),

            if (widget.isEdit) ...[
              AppButton(
                text: LocaleKeys.transactionUpsertCopyTransaction.tr(),
                variant: AppButtonVariant.outlined,
                onPressed: _onCopyTransaction,
                leadingIcon: const Icon(Icons.copy_outlined),
              ),
              const SizedBox(height: 16),
            ],

            // * Submit Button
            BlocBuilder<TransactionBloc, TransactionState>(
              buildWhen: (prev, curr) => prev.writeStatus != curr.writeStatus,
              builder: (context, state) {
                return AppButton(
                  text: widget.isEdit
                      ? LocaleKeys.transactionUpsertSaveChanges.tr()
                      : LocaleKeys.transactionUpsertAddTransaction.tr(),
                  isLoading: state.isWriting,
                  onPressed: state.isWriting ? null : _onSubmit,
                  leadingIcon: Icon(
                    widget.isEdit ? Icons.save_outlined : Icons.add,
                  ),
                );
              },
            ),
            const SizedBox(height: 16),

            // * Delete Button (only for edit mode)
            if (widget.isEdit) ...[
              BlocBuilder<TransactionBloc, TransactionState>(
                buildWhen: (prev, curr) => prev.writeStatus != curr.writeStatus,
                builder: (context, state) {
                  return AppButton(
                    text: LocaleKeys.transactionUpsertDeleteTransaction.tr(),
                    variant: AppButtonVariant.outlined,
                    color: AppButtonColor.error,
                    isLoading: state.isWriting,
                    onPressed: state.isWriting ? null : _onDelete,
                    leadingIcon: const Icon(Icons.delete_outline),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TransactionTypeSelector extends StatelessWidget {
  final CategoryType selectedType;
  final ValueChanged<CategoryType> onTypeChanged;

  const _TransactionTypeSelector({
    required this.selectedType,
    required this.onTypeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.5,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TypeButton(
              label: LocaleKeys.transactionUpsertTypeExpense.tr(),
              icon: Icons.arrow_downward,
              isSelected: selectedType == CategoryType.expense,
              color: context.semantic.error,
              onTap: () => onTypeChanged(CategoryType.expense),
            ),
          ),
          Expanded(
            child: _TypeButton(
              label: LocaleKeys.transactionUpsertTypeIncome.tr(),
              icon: Icons.arrow_upward,
              isSelected: selectedType == CategoryType.income,
              color: context.semantic.success,
              onTap: () => onTypeChanged(CategoryType.income),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final Color color;
  final VoidCallback onTap;

  const _TypeButton({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: isSelected ? Border.all(color: color, width: 1.5) : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected ? color : context.colorScheme.outline,
            ),
            const SizedBox(width: 8),
            AppText(
              label,
              style: AppTextStyle.labelLarge,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              color: isSelected ? color : context.colorScheme.outline,
            ),
          ],
        ),
      ),
    );
  }
}
