import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:go_router/go_router.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/core/extensions/theme_extension.dart';
import 'package:ikuyo_finance/core/utils/toast_helper.dart';
import 'package:ikuyo_finance/features/auto_transaction/bloc/auto_transaction_bloc.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/create_auto_item_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/update_auto_item_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/widgets/auto_item_fields.dart';
import 'package:ikuyo_finance/shared/widgets/app_button.dart';
import 'package:ikuyo_finance/shared/widgets/app_text.dart';
import 'package:ikuyo_finance/shared/widgets/screen_wrapper.dart';

class AutoTransactionItemUpsertScreen extends StatefulWidget {
  final AutoTransactionGroup group;
  final AutoTransactionItem? item;

  const AutoTransactionItemUpsertScreen({
    super.key,
    required this.group,
    this.item,
  });

  bool get isEdit => item != null;

  @override
  State<AutoTransactionItemUpsertScreen> createState() =>
      _AutoTransactionItemUpsertScreenState();
}

class _AutoTransactionItemUpsertScreenState
    extends State<AutoTransactionItemUpsertScreen> {
  final _formKey = GlobalKey<FormBuilderState>();
  final _fields = GlobalKey<AutoItemFieldsState>();
  void _handleWriteStatus(BuildContext context, AutoTransactionState state) {
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final action = state.writeAction;
    if (action != AutoTransactionWriteAction.itemCreate &&
        action != AutoTransactionWriteAction.itemUpdate &&
        action != AutoTransactionWriteAction.itemDelete) {
      return;
    }
    if (state.writeStatus == AutoTransactionWriteStatus.success) {
      ToastHelper.instance.showSuccess(
        context: context,
        title:
            state.writeSuccessMessage ??
            LocaleKeys.autoTransactionItemUpsertUpsertSuccess.tr(),
      );
      context.read<AutoTransactionBloc>().add(const AutoWriteStatusReset());
      context.pop(true);
    } else if (state.writeStatus == AutoTransactionWriteStatus.failure) {
      ToastHelper.instance.showError(
        context: context,
        title:
            state.writeErrorMessage ??
            LocaleKeys.autoTransactionItemUpsertUpsertError.tr(),
      );
      context.read<AutoTransactionBloc>().add(const AutoWriteStatusReset());
    }
  }

  void _onSubmit() {
    if (!(_formKey.currentState?.saveAndValidate() ?? false)) return;

    final template = _fields.currentState!.template(
      _formKey.currentState!.value,
    );
    final bloc = context.read<AutoTransactionBloc>();

    // * Mode edit memperbarui item yang ada, bukan membuat duplikat (AUTO-4)
    if (widget.isEdit) {
      bloc.add(
        AutoItemUpdated(
          params: UpdateAutoItemParams(
            ulid: widget.item!.ulid,
            template: template,
          ),
        ),
      );
      return;
    }

    bloc.add(
      AutoItemCreated(
        params: CreateAutoItemParams(
          groupUlid: widget.group.ulid,
          template: template,
          sortOrder: bloc.state.currentItems.length,
        ),
      ),
    );
  }

  void _onDelete() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: AppText(
          LocaleKeys.autoTransactionItemUpsertDeleteTitle.tr(),
          style: AppTextStyle.titleMedium,
          fontWeight: FontWeight.bold,
        ),
        content: AppText(
          LocaleKeys.autoTransactionItemUpsertDeleteConfirm.tr(),
          style: AppTextStyle.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: AppText(
              LocaleKeys.sharedMessageCancel.tr(),
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.read<AutoTransactionBloc>().add(
                AutoItemDeleted(ulid: widget.item!.ulid),
              );
            },
            child: AppText(
              LocaleKeys.autoTransactionItemUpsertDelete.tr(),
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
    return BlocListener<AutoTransactionBloc, AutoTransactionState>(
      listenWhen: (prev, curr) => prev.writeStatus != curr.writeStatus,
      listener: _handleWriteStatus,
      child: Scaffold(
        appBar: AppBar(
          title: AppText(
            widget.isEdit
                ? LocaleKeys.autoTransactionItemUpsertEditTitle.tr()
                : LocaleKeys.autoTransactionItemUpsertAddTitle.tr(),
            style: AppTextStyle.titleLarge,
            fontWeight: FontWeight.bold,
          ),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.pop(),
          ),
          actions: [
            if (widget.isEdit)
              IconButton(
                icon: Icon(Icons.delete_outline, color: context.semantic.error),
                onPressed: _onDelete,
              ),
          ],
        ),
        body: BlocBuilder<AutoTransactionBloc, AutoTransactionState>(
          buildWhen: (prev, curr) => prev.isWriting != curr.isWriting,
          builder: (context, autoState) {
            return ScreenWrapper(
              child: FormBuilder(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AutoItemFields(key: _fields, item: widget.item),
                      const SizedBox(height: 24),
                      AppButton(
                        text: LocaleKeys.autoTransactionItemUpsertSave.tr(),
                        isLoading: autoState.isWriting,
                        onPressed: _onSubmit,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
