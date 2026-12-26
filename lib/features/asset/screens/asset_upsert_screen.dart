import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:go_router/go_router.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/core/router/app_routes.dart';
import 'package:ikuyo_finance/core/extensions/theme_extension.dart';
import 'package:ikuyo_finance/core/utils/toast_helper.dart';
import 'package:ikuyo_finance/features/asset/bloc/asset_bloc.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/asset/models/create_asset_params.dart';
import 'package:ikuyo_finance/features/asset/models/update_asset_params.dart';
import 'package:ikuyo_finance/features/asset/validators/create_asset_validator.dart';
import 'package:ikuyo_finance/features/asset/validators/update_asset_validator.dart';
import 'package:ikuyo_finance/shared/utils/icon_registry.dart';
import 'package:ikuyo_finance/shared/widgets/app_button.dart';
import 'package:ikuyo_finance/shared/widgets/app_dropdown.dart';
import 'package:ikuyo_finance/shared/widgets/app_file_picker.dart';
import 'package:ikuyo_finance/shared/widgets/app_text.dart';
import 'package:ikuyo_finance/shared/widgets/app_text_field.dart';
import 'package:ikuyo_finance/shared/widgets/currency_dropdown.dart';
import 'package:ikuyo_finance/shared/widgets/screen_wrapper.dart';

class AssetUpsertScreen extends StatefulWidget {
  final Asset? asset;
  final bool isCopy;

  const AssetUpsertScreen({super.key, this.asset, this.isCopy = false});

  bool get isEdit => asset != null && !isCopy;

  @override
  State<AssetUpsertScreen> createState() => _AssetUpsertScreenState();
}

class _AssetUpsertScreenState extends State<AssetUpsertScreen> {
  final _formKey = GlobalKey<FormBuilderState>();
  final _filePickerKey = GlobalKey<AppFilePickerState>();
  CurrencyCode? _picked;
  bool _locked = false;

  CurrencyCode get _currency =>
      _picked ??
      (widget.asset == null
          ? context.mainCurrency
          : context.currencyOf(widget.asset!.currency));

  CurrencyCode? get _originalCurrency =>
      widget.asset == null ? null : context.currencyOf(widget.asset!.currency);

  /// Saldo lama tidak boleh dipakai untuk mata uang lain
  bool get _needsNewBalance =>
      _originalCurrency != null && _originalCurrency != _currency;

  @override
  void initState() {
    super.initState();
    if (widget.isEdit) {
      _locked = context.read<AssetBloc>().isCurrencyLocked(widget.asset!);
    }
  }

  void _handleWriteStatus(BuildContext context, AssetState state) {
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final action = state.writeAction;
    if (action != AssetWriteAction.create &&
        action != AssetWriteAction.update &&
        action != AssetWriteAction.delete) {
      return;
    }
    if (state.writeStatus == AssetWriteStatus.success) {
      ToastHelper.instance.showSuccess(
        context: context,
        title: state.writeSuccessMessage ?? LocaleKeys.assetUpsertSuccess.tr(),
      );
      context.read<AssetBloc>().add(const AssetWriteStatusReset());
      context.pop(true);
    } else if (state.writeStatus == AssetWriteStatus.failure) {
      ToastHelper.instance.showError(
        context: context,
        title:
            state.writeErrorMessage ?? LocaleKeys.assetUpsertErrorOccurred.tr(),
      );
      context.read<AssetBloc>().add(const AssetWriteStatusReset());
    }
  }

  void _onSubmit() {
    if (_formKey.currentState?.saveAndValidate() ?? false) {
      final values = _formKey.currentState!.value;
      final name = values['name'] as String;
      final type = AssetType.values[values['type'] as int];
      final balanceStr = values['balance'] as String?;

      final balance =
          CurrencyInput.parse(balanceStr, Currency.getByCode(_currency)) ?? 0;

      // * Get icon path from file picker
      String? iconPath;
      final iconFiles = values['icon'] as List<PlatformFile>?;
      if (iconFiles != null && iconFiles.isNotEmpty) {
        iconPath = iconFiles.first.path;
      }

      if (widget.isEdit) {
        context.read<AssetBloc>().add(
          AssetUpdated(
            params: UpdateAssetParams(
              ulid: widget.asset!.ulid,
              name: name,
              type: type,
              currency: _currency,
              // * Saldo yang tidak diubah tidak ditulis: bisa sudah basi
              balance:
                  !_needsNewBalance &&
                      balance ==
                          context.amountOf(
                            widget.asset!.balanceMinor,
                            _currency,
                          )
                  ? null
                  : balance,
              icon: iconPath ?? widget.asset!.icon,
            ),
          ),
        );
      } else {
        context.read<AssetBloc>().add(
          AssetCreated(
            params: CreateAssetParams(
              name: name,
              type: type,
              balance: balance,
              currency: _currency,
              icon: iconPath ?? (widget.isCopy ? widget.asset?.icon : null),
            ),
          ),
        );
      }
    }
  }

  void _onDelete() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: AppText(
          LocaleKeys.assetUpsertDeleteTitle.tr(),
          style: AppTextStyle.titleMedium,
          fontWeight: FontWeight.bold,
        ),
        content: AppText(
          LocaleKeys.assetUpsertDeleteConfirm.tr(),
          style: AppTextStyle.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: AppText(
              LocaleKeys.assetUpsertCancel.tr(),
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.read<AssetBloc>().add(
                AssetDeleted(ulid: widget.asset!.ulid),
              );
            },
            child: AppText(
              LocaleKeys.assetUpsertDelete.tr(),
              color: context.semantic.error,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AssetBloc, AssetState>(
      listenWhen: (prev, curr) => prev.writeStatus != curr.writeStatus,
      listener: _handleWriteStatus,
      child: Scaffold(
        appBar: AppBar(
          title: AppText(
            widget.isEdit
                ? LocaleKeys.assetUpsertEditTitle.tr()
                : (widget.isCopy
                      ? LocaleKeys.assetUpsertCopyTitle.tr()
                      : LocaleKeys.assetUpsertAddTitle.tr()),
            style: AppTextStyle.titleLarge,
            fontWeight: FontWeight.bold,
          ),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.pop(),
          ),
        ),
        body: ScreenWrapper(
          child: FormBuilder(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // * Asset Type Dropdown
                  AppDropdown<int>(
                    name: 'type',
                    label: LocaleKeys.assetUpsertTypeLabel.tr(),
                    hintText: LocaleKeys.assetUpsertTypeHint.tr(),
                    initialValue: widget.asset?.type ?? AssetType.cash.index,
                    prefixIcon: const Icon(
                      Icons.account_balance_wallet_outlined,
                    ),
                    items: [
                      AppDropdownItem(
                        value: AssetType.cash.index,
                        label: LocaleKeys.assetTypesCash.tr(),
                        icon: const Icon(
                          Icons.wallet_outlined,
                          size: 20,
                          color: Colors.green,
                        ),
                      ),
                      AppDropdownItem(
                        value: AssetType.bank.index,
                        label: LocaleKeys.assetTypesBank.tr(),
                        icon: const Icon(
                          Icons.account_balance_outlined,
                          size: 20,
                          color: Colors.blue,
                        ),
                      ),
                      AppDropdownItem(
                        value: AssetType.eWallet.index,
                        label: LocaleKeys.assetTypesEWallet.tr(),
                        icon: const Icon(
                          Icons.phone_android_outlined,
                          size: 20,
                          color: Colors.orange,
                        ),
                      ),
                      AppDropdownItem(
                        value: AssetType.stock.index,
                        label: LocaleKeys.assetTypesStock.tr(),
                        icon: const Icon(
                          Icons.trending_up_outlined,
                          size: 20,
                          color: Colors.purple,
                        ),
                      ),
                      AppDropdownItem(
                        value: AssetType.crypto.index,
                        label: LocaleKeys.assetTypesCrypto.tr(),
                        icon: const Icon(
                          Icons.currency_bitcoin_outlined,
                          size: 20,
                          color: Colors.amber,
                        ),
                      ),
                    ],
                    validator: widget.isEdit
                        ? UpdateAssetValidator.type
                        : CreateAssetValidator.type,
                  ),
                  const SizedBox(height: 24),

                  // * Name Field
                  AppTextField(
                    name: 'name',
                    label: LocaleKeys.assetUpsertNameLabel.tr(),
                    initialValue: widget.asset?.name,
                    placeHolder: LocaleKeys.assetUpsertNamePlaceholder.tr(),
                    validator: widget.isEdit
                        ? UpdateAssetValidator.name
                        : CreateAssetValidator.name,
                    prefixIcon: const Icon(Icons.label_outline),
                  ),
                  const SizedBox(height: 24),

                  CurrencyDropdown(
                    value: _currency,
                    enabled: !_locked,
                    onChanged: (code) {
                      final old = widget.asset?.balanceMinor;
                      _formKey.currentState?.fields['balance']?.didChange(
                        code == _originalCurrency && old != null
                            ? CurrencyInput.formatMinor(
                                old,
                                Currency.getByCode(code),
                              )
                            : '',
                      );
                      setState(() => _picked = code);
                    },
                  ),
                  if (_locked || _needsNewBalance) ...[
                    const SizedBox(height: 4),
                    AppText(
                      _locked
                          ? LocaleKeys.currencyAssetLocked.tr()
                          : LocaleKeys.currencyNewAmountNeeded.tr(
                              namedArgs: {
                                'from': _originalCurrency!.name.toUpperCase(),
                                'to': _currency.name.toUpperCase(),
                              },
                            ),
                      style: AppTextStyle.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 24),

                  // * Balance Field, dalam mata uang aset ini
                  AppTextField(
                    key: ValueKey('balance_${_currency.name}'),
                    name: 'balance',
                    label:
                        (widget.isEdit
                                ? LocaleKeys.assetUpsertCurrentBalanceLabel
                                : LocaleKeys.assetUpsertBalanceLabel)
                            .tr(),
                    currency: _currency,
                    allowNegative: widget.isEdit,
                    initialValue: widget.asset == null || _needsNewBalance
                        ? null
                        : context
                              .amountOf(widget.asset!.balanceMinor, _currency)
                              .toStringAsFixed(CurrencyBook.digits(_currency)),
                    placeHolder: '0',
                    type: AppTextFieldType.currency,
                    validator: (value) {
                      final currency = Currency.getByCode(_currency);
                      // * Kosong berarti 0, jadi saldo lama harus diisi ulang
                      if (_needsNewBalance &&
                          widget.asset!.balanceMinor != 0 &&
                          (value == null || value.isEmpty)) {
                        return LocaleKeys.currencyNewAmountNeeded.tr(
                          namedArgs: {
                            'from': _originalCurrency!.name.toUpperCase(),
                            'to': _currency.name.toUpperCase(),
                          },
                        );
                      }
                      final old = widget.asset?.balanceMinor ?? 0;
                      final isUnchanged =
                          old == 0 && (value == null || value.isEmpty) ||
                          !_needsNewBalance &&
                              value == CurrencyInput.formatMinor(old, currency);
                      if (widget.isEdit && isUnchanged) return null;
                      return widget.isEdit
                          ? UpdateAssetValidator.balance(value, currency)
                          : CreateAssetValidator.balance(value, currency);
                    },
                    prefixIcon: const Icon(Icons.attach_money_outlined),
                  ),
                  const SizedBox(height: 24),

                  // * Icon File Picker with current preview
                  if (widget.asset?.icon != null) ...[
                    AppText(
                      widget.isCopy
                          ? LocaleKeys.assetUpsertOriginalIconLabel.tr()
                          : LocaleKeys.assetUpsertCurrentIconLabel.tr(),
                      style: AppTextStyle.labelMedium,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: context.colorScheme.outline.withValues(
                            alpha: 0.3,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          _buildIconPreview(widget.asset!.icon!, size: 48),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AppText(
                              widget.asset!.icon!.split('/').last,
                              style: AppTextStyle.bodySmall,
                              color: context.colorScheme.onSurfaceVariant,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  AppFilePicker(
                    key: _filePickerKey,
                    name: 'icon',
                    label: widget.isEdit
                        ? LocaleKeys.assetUpsertChangeIcon.tr()
                        : LocaleKeys.assetUpsertIconLabel.tr(),
                    hintText: LocaleKeys.assetUpsertIconHint.tr(),
                    fileType: FileType.image,
                    allowMultiple: false,
                    maxFiles: 1,
                    maxSizeInMB: 2,
                  ),
                  const SizedBox(height: 32),

                  // * Submit Button
                  BlocBuilder<AssetBloc, AssetState>(
                    buildWhen: (prev, curr) =>
                        prev.writeStatus != curr.writeStatus,
                    builder: (context, state) {
                      return AppButton(
                        text: widget.isEdit
                            ? LocaleKeys.assetUpsertSaveChanges.tr()
                            : LocaleKeys.assetUpsertAddAsset.tr(),
                        isLoading: state.isWriting,
                        onPressed: state.isWriting ? null : _onSubmit,
                        leadingIcon: Icon(
                          widget.isEdit ? Icons.save_outlined : Icons.add,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  if (widget.isEdit) ...[
                    AppButton(
                      text: LocaleKeys.assetUpsertCopyAsset.tr(),
                      variant: AppButtonVariant.outlined,
                      onPressed: () => context.pushNamed(
                        AppRoutes.assetAddName,
                        extra: widget.asset,
                      ),
                      leadingIcon: const Icon(Icons.copy_outlined),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // * Delete Button (only for edit mode)
                  if (widget.isEdit) ...[
                    BlocBuilder<AssetBloc, AssetState>(
                      buildWhen: (prev, curr) =>
                          prev.writeStatus != curr.writeStatus,
                      builder: (context, state) {
                        return AppButton(
                          text: LocaleKeys.assetUpsertDeleteAsset.tr(),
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
          ),
        ),
      ),
    );
  }

  /// * Adaptive icon preview - handles icon key or file images
  Widget _buildIconPreview(String iconData, {double size = 48}) {
    // * Try getting icon from registry
    final icon = IconRegistry.getIcon(iconData);
    if (icon != null) {
      return Icon(icon, size: size, color: context.colorScheme.primary);
    }

    // * Skip old asset paths (no longer supported)
    if (iconData.startsWith('assets/')) {
      return Icon(
        Icons.image_outlined,
        size: size,
        color: context.colorScheme.primary,
      );
    }

    // * Otherwise treat as file path (user uploaded image)
    final file = File(iconData);
    return Image.file(
      file,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Icon(
        Icons.broken_image_outlined,
        size: size,
        color: context.colorScheme.error,
      ),
    );
  }
}
